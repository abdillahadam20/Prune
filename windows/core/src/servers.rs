//! Programs that wait for visitors on a port and work inside a project, such as a dev server. Only reads.
//! There is no stopping here: Windows can only send Ctrl+C to everything in the same console, or end a program by force.

use crate::paths::{is_inside, key, real};
use crate::processes;
use serde::Serialize;
use std::collections::{BTreeSet, HashMap};
use std::path::{Path, PathBuf};
use sysinfo::{Pid, ProcessRefreshKind, ProcessesToUpdate, System, UpdateKind};

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Starter { Claude, Terminal }

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RunningServer {
    pub pid: u32,
    pub name: String,
    pub folder: PathBuf,
    pub ports: Vec<u16>,
    /// Seconds since 1970.
    pub started_at: u64,
    pub memory: u64,
    /// What it is, such as Next.js. None when Prune does not know it.
    pub kind: Option<&'static str>,
    /// None when that program is closed.
    pub starter: Option<Starter>,
}

/// They open ports for themselves, not for someone to visit.
const NOT_SERVERS: &[&str] = &["claude", "adb"];
/// Windows hands out ports from here on by itself. Nobody picked them, so nobody visits them.
const FIRST_TEMPORARY: u16 = if cfg!(target_os = "linux") { 32768 } else { 49152 };

pub fn scan(folders: &[PathBuf]) -> Vec<RunningServer> {
    let ports = listening();
    if ports.is_empty() { return vec![] }
    let Ok(mut system) = System::new() else { return vec![] };
    let what = ProcessRefreshKind::nothing().with_exe(UpdateKind::Always).with_cwd(UpdateKind::Always).with_memory().without_tasks();
    system.refresh_processes_specifics(ProcessesToUpdate::All, true, what);
    let folders: Vec<PathBuf> = folders.iter().map(|folder| real(folder)).collect();
    let mut found: Vec<RunningServer> = ports.into_iter().filter_map(|(pid, ports)| {
        let process = system.process(Pid::from_u32(pid))?;
        let name = processes::short_name(process.name());
        let folder = process.cwd().filter(|path| path.parent().is_some()).map(real)?;
        if NOT_SERVERS.contains(&name.as_str()) || !folders.iter().any(|place| is_inside(&folder, place)) { return None }
        Some(RunningServer { pid, name, folder, ports: ports.into_iter().collect(), started_at: process.start_time(), memory: process.memory(), kind: None, starter: starter(&system, pid) })
    }).collect();
    // The commands of these few only.
    let pids: Vec<Pid> = found.iter().map(|server| Pid::from_u32(server.pid)).collect();
    system.refresh_processes_specifics(ProcessesToUpdate::Some(&pids), false, ProcessRefreshKind::nothing().with_cmd(UpdateKind::Always).without_tasks());
    for server in &mut found {
        let words: Vec<String> = system.process(Pid::from_u32(server.pid)).map_or(vec![], |process| process.cmd().iter().take(8).map(|word| word.to_string_lossy().into_owned()).collect());
        server.kind = kind(&words);
    }
    found.sort_by(|a, b| (&a.ports, a.pid).cmp(&(&b.ports, b.pid)));
    found
}

/// Those in the given folder. A worktree can sit inside another one, and then the inner one has it.
pub fn in_folder(folder: &Path, servers: &[RunningServer], folders: &[PathBuf]) -> Vec<RunningServer> {
    servers.iter().filter(|server| {
        let innermost = folders.iter().map(|place| real(place)).filter(|place| is_inside(&server.folder, place)).max_by_key(|place| key(place).len());
        innermost.is_some_and(|place| key(&place) == key(&real(folder)))
    }).cloned().collect()
}

/// Goes up from the program to whoever started it. Claude runs its commands in a shell too, so it wins.
fn starter(system: &System, pid: u32) -> Option<Starter> {
    let mut current = system.process(Pid::from_u32(pid))?;
    let mut has_shell = false;
    for _ in 0..20 {
        // Windows gives numbers out again: a parent that is younger is someone else.
        let Some(parent) = current.parent().and_then(|pid| system.process(pid)).filter(|parent| parent.start_time() <= current.start_time()) else { break };
        let name = processes::short_name(parent.name());
        if name == "claude" { return Some(Starter::Claude) }
        has_shell |= processes::is_shell(&name);
        current = parent;
    }
    has_shell.then_some(Starter::Terminal)
}

/// What a server is, from the command it was started with. The command itself never leaves this file: it can hold a password.
fn kind(words: &[String]) -> Option<&'static str> {
    let (program, rest) = words.split_first()?;
    if program.replace('\\', "/").contains("/go-build") { return Some("Go") }
    if let Some(known) = tool(program.split(" (").next().unwrap_or(program)) { return Some(known) }
    // Then the script or module it runs. What comes after that belongs to the user.
    let first = rest.iter().position(|word| !word.starts_with('-'));
    if let Some(module) = rest.iter().position(|word| word == "-m").filter(|module| first.is_none_or(|first| *module < first)) { return rest.get(module + 1).and_then(|word| tool(word)) }
    tool(rest.get(first?)?)
}

fn tool(path: &str) -> Option<&'static str> {
    let path = path.replace('\\', "/").to_lowercase();
    let parts: Vec<&str> = path.split('/').filter(|part| !part.is_empty()).collect();
    let last = parts.last()?;
    let last = [".exe", ".cmd", ".js"].iter().find_map(|ending| last.strip_suffix(ending)).unwrap_or(last);
    // node_modules/vite/bin/vite.js: the package says it, the innermost one.
    known(last).or_else(|| known(parts.get(parts.iter().rposition(|part| *part == "node_modules")? + 1)?))
}

fn known(name: &str) -> Option<&'static str> {
    Some(match name {
        "next" | "next-server" => "Next.js",
        "nuxt" | "nuxi" | "@nuxt" => "Nuxt",
        "vite" => "Vite",
        "astro" => "Astro",
        "webpack" | "webpack-dev-server" => "Webpack",
        "react-scripts" => "Create React App",
        "ng" | "@angular" => "Angular",
        "storybook" => "Storybook",
        "expo" => "Expo",
        "gatsby" => "Gatsby",
        "wrangler" => "Wrangler",
        "http-server" => "http-server",
        "json-server" => "json-server",
        "http.server" => "Python http.server",
        "uvicorn" => "Uvicorn",
        "gunicorn" => "Gunicorn",
        "flask" => "Flask",
        "manage.py" => "Django",
        "jupyter-lab" | "jupyter-notebook" => "Jupyter",
        "puma" | "rails" => "Rails",
        "artisan" => "Laravel",
        "ngrok" => "ngrok",
        "cloudflared" => "cloudflared",
        "postgres" => "PostgreSQL",
        "mysqld" => "MySQL",
        "redis-server" => "Redis",
        "mongod" => "MongoDB",
        _ => return None,
    })
}

type Ports = HashMap<u32, BTreeSet<u16>>;

/// Which program waits on which ports.
#[cfg(windows)]
fn listening() -> Ports {
    use windows::Win32::NetworkManagement::IpHelper::{MIB_TCP6ROW_OWNER_PID, MIB_TCPROW_OWNER_PID};
    use windows::Win32::Networking::WinSock::{AF_INET, AF_INET6};
    let mut found = Ports::new();
    let mut add = |pid: u32, port: u32| {
        // The port is in the first two bytes, as it goes over the network.
        let port = u16::from_be(port as u16);
        if port > 0 && port < FIRST_TEMPORARY { found.entry(pid).or_default().insert(port); }
    };
    for row in rows::<MIB_TCPROW_OWNER_PID>(AF_INET.0) { add(row.dwOwningPid, row.dwLocalPort) }
    for row in rows::<MIB_TCP6ROW_OWNER_PID>(AF_INET6.0) { add(row.dwOwningPid, row.dwLocalPort) }
    found
}

/// The table is a count and then the rows. `T` has to be the row that belongs to `family`.
#[cfg(windows)]
fn rows<T: Copy>(family: u16) -> Vec<T> {
    use windows::Win32::NetworkManagement::IpHelper::{GetExtendedTcpTable, TCP_TABLE_OWNER_PID_LISTENER};
    let mut size = 0u32;
    // It can grow between the two calls.
    for _ in 0..5 {
        // Whole numbers of four bytes, because the rows are made of those.
        let mut table = vec![0u32; size as usize / 4 + 1];
        size = table.len() as u32 * 4;
        // SAFETY: `table` is writable for `size` bytes and lives through the call, which writes no more than that.
        let answer = unsafe { GetExtendedTcpTable(Some(table.as_mut_ptr().cast()), &mut size, false, family.into(), TCP_TABLE_OWNER_PID_LISTENER, 0) };
        if answer == 0 {
            let room = (table.len() - 1) * 4 / size_of::<T>();
            let count = (table[0] as usize).min(room);
            // SAFETY: the rows start after the count, are made of u32 and bytes, and `count` of them fit in `table`.
            return (0..count).map(|index| unsafe { table.as_ptr().add(1).cast::<T>().add(index).read_unaligned() }).collect();
        }
        const TOO_SMALL: u32 = 122;
        if answer != TOO_SMALL { return vec![] }
    }
    vec![]
}

/// Empty on a Mac, where the Mac app has its own way.
#[cfg(not(windows))]
fn listening() -> Ports {
    let mut found = crate::linux::ports();
    for ports in found.values_mut() { ports.retain(|port| *port < FIRST_TEMPORARY) }
    found.retain(|_, ports| !ports.is_empty());
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn says_what_a_server_is() {
        let kind = |words: &[&str]| kind(&words.iter().map(|word| word.to_string()).collect::<Vec<_>>());
        assert_eq!(kind(&["node", r"C:\r\node_modules\next\dist\server\lib\start-server.js"]), Some("Next.js"));
        assert_eq!(kind(&["C:\\Program Files\\nodejs\\node.exe", "--inspect", r"C:\r\node_modules\vite\bin\vite.js", "--port", "3000"]), Some("Vite"));
        assert_eq!(kind(&["python.exe", "-m", "http.server", "8931"]), Some("Python http.server"));
        assert_eq!(kind(&["python", "manage.py", "runserver"]), Some("Django"));
        assert_eq!(kind(&[r"C:\Users\dina\AppData\Local\Temp\go-build12\b001\exe\api.exe"]), Some("Go"));
        assert_eq!(kind(&["ngrok.exe", "http", "80"]), Some("ngrok"));
        // Only the program and its script count, not what the user passes on.
        for words in [&["node", "server.js", "vite"][..], &["node"], &["node", "-m"], &["node", "a.js", "-m", "flask"], &[]] { assert_eq!(kind(words), None, "{words:?}") }
    }

    #[test]
    fn gives_a_server_to_the_innermost_worktree() {
        let server = RunningServer { pid: 1, name: "node".into(), folder: "/r/app/.claude/worktrees/one/web".into(), ports: vec![3000], started_at: 0, memory: 0, kind: None, starter: None };
        let folders: Vec<PathBuf> = ["/r/app", "/r/app/.claude/worktrees/one", "/r/app/.claude/worktrees/on"].map(PathBuf::from).into();
        let counts: Vec<usize> = folders.iter().map(|folder| in_folder(folder, std::slice::from_ref(&server), &folders).len()).collect();
        assert_eq!(counts, [0, 1, 0]);
    }

    #[cfg(windows)]
    #[test]
    fn finds_who_waits_on_a_port() {
        for address in ["127.0.0.1", "[::1]"] {
            // Windows would pick a temporary one by itself.
            let Some(open) = (20_000..20_100).find_map(|port| std::net::TcpListener::bind(format!("{address}:{port}")).ok()) else { panic!("no free port") };
            let port = open.local_addr().unwrap().port();
            assert!(listening()[&std::process::id()].contains(&port), "{address}");
            let folder = std::env::current_dir().unwrap();
            let found = scan(&[folder]);
            assert!(found.iter().any(|server| server.pid == std::process::id() && server.ports.contains(&port) && server.memory > 0), "{found:?}");
        }
    }
}
