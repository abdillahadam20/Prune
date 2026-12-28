//! Apps with a window, what each of them takes in memory, and how to close one the normal way.

use crate::cleaner::{Note, Outcome, Reason};
use crate::icons::IconSource;
use crate::paths::{is_inside, real};
use crate::processes::is_shell;
use serde::Serialize;
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};
use sysinfo::{ProcessRefreshKind, ProcessesToUpdate, System, UpdateKind};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct OpenApp {
    pub pid: u32,
    pub name: String,
    /// Seconds since 1970. With the pid it names one run of the app: Windows gives pids out again.
    pub started_at: u64,
    /// Its own and its helpers', only what sits in the PC's memory right now.
    pub memory: i64,
    /// A program that runs in it, such as a server in a terminal. Closing the app would end that too.
    pub program: Option<String>,
    #[serde(skip)]
    pub icon: Option<IconSource>,
}

/// One process, as far as this file needs it.
#[derive(Clone, Debug)]
struct Node { pid: u32, parent: Option<u32>, started_at: u64, name: String, program: Option<PathBuf>, memory: i64 }

/// Parts of Windows that own windows. Closing them closes the desktop, or other apps' windows.
const OFF_LIMITS: &[&str] = &["explorer", "applicationframehost", "textinputhost", "shellexperiencehost", "startmenuexperiencehost",
                              "searchhost", "searchapp", "lockapp", "dwm", "csrss", "winlogon", "sihost", "taskmgr", "systemsettings"];

/// Biggest first. Linux does not say which windows are open, but it starts every app in a group of its own.
#[cfg(target_os = "linux")]
pub fn open_apps() -> Option<Vec<OpenApp>> {
    let nodes = nodes()?;
    let launchers: Vec<_> = crate::desktop::launchers().into_iter().filter(|launcher| !launcher.is_hidden).map(|launcher| { let program = launcher.program(); (launcher, program) }).collect();
    let launcher_of = |node: &Node| {
        let group = std::fs::read_to_string(format!("/proc/{}/cgroup", node.pid)).ok().and_then(|text| crate::linux::app_of(&text));
        // Desktops without such groups: then the program itself has to match.
        group.and_then(|id| launchers.iter().position(|(launcher, _)| launcher.id == id))
            .or_else(|| { let running = real(node.program.as_deref()?); launchers.iter().position(|(launcher, program)| program.as_ref().is_some_and(|program| launcher.started(program, &running))) })
    };
    let kinds: HashMap<u32, usize> = nodes.iter().filter(|node| node.pid != std::process::id()).filter_map(|node| Some((node.pid, launcher_of(node)?))).collect();
    // The first of its family is the app; the others are its helpers.
    let apps: HashSet<u32> = nodes.iter().filter(|node| kinds.get(&node.pid).is_some_and(|kind| node.parent.and_then(|parent| kinds.get(&parent)) != Some(kind))).map(|node| node.pid).collect();
    let loads = loads(&apps, &nodes);
    let mut open: Vec<OpenApp> = nodes.iter().filter(|node| apps.contains(&node.pid)).filter_map(|node| {
        let (memory, program) = loads.get(&node.pid).cloned().unwrap_or_default();
        let (launcher, _) = &launchers[*kinds.get(&node.pid)?];
        Some(OpenApp { pid: node.pid, name: launcher.name.clone(), started_at: node.started_at, memory, program, icon: launcher.picture() })
    }).collect();
    open.sort_by(|a, b| b.memory.cmp(&a.memory).then(a.pid.cmp(&b.pid)));
    Some(open)
}

/// Biggest first. None when Windows does not tell.
#[cfg(not(target_os = "linux"))]
pub fn open_apps() -> Option<Vec<OpenApp>> {
    let nodes = nodes()?;
    let owners: HashSet<u32> = windows_of_apps().into_iter().map(|(_, pid)| pid).collect();
    let apps: HashSet<u32> = nodes.iter().filter(|node| owners.contains(&node.pid) && !is_off_limits(node)).map(|node| node.pid).collect();
    let loads = loads(&apps, &nodes);
    let mut open: Vec<OpenApp> = nodes.iter().filter(|node| apps.contains(&node.pid)).map(|node| {
        let (memory, program) = loads.get(&node.pid).cloned().unwrap_or_default();
        OpenApp { pid: node.pid, name: title(node), started_at: node.started_at, memory, program, icon: node.program.as_deref().and_then(IconSource::of_program) }
    }).collect();
    open.sort_by(|a, b| b.memory.cmp(&a.memory).then(a.pid.cmp(&b.pid)));
    Some(open)
}

/// Asks the app to close, exactly like its X button. It may still ask about unsaved files; it is never forced.
/// Call it only from the plan, after the user confirmed.
pub fn close(app: &OpenApp, patience: Duration) -> Outcome {
    // Linux has no way to press an app's X for the user. A signal would end it with unsaved work, so Prune only shows it.
    if cfg!(target_os = "linux") { return Outcome::Skipped { reason: Reason::OffLimits } }
    let Some(nodes) = nodes() else { return Outcome::Failed { reason: Reason::NotResponding } };
    let Some(node) = nodes.iter().find(|node| node.pid == app.pid && node.started_at == app.started_at) else { return Outcome::Skipped { reason: Reason::AlreadyClosed } };
    if is_off_limits(node) { return Outcome::Skipped { reason: Reason::OffLimits } }
    let (_, program) = loads(&HashSet::from([app.pid]), &nodes).remove(&app.pid).unwrap_or_default();
    if program.is_some() { return Outcome::Skipped { reason: Reason::ProgramRunning } }
    let open = windows_of_apps();
    // An app that this one started counts for itself, and stays.
    let apps: HashSet<u32> = open.iter().map(|(_, pid)| *pid).chain([app.pid]).collect();
    let family: Vec<Node> = owned(&apps, &nodes).into_iter().filter(|(owner, _)| owner.pid == app.pid).map(|(_, node)| node.clone()).collect();
    let windows: Vec<isize> = open.into_iter().filter(|(_, pid)| *pid == app.pid).map(|(window, _)| window).collect();
    if windows.is_empty() { return Outcome::Skipped { reason: Reason::AlreadyClosed } }
    // Every window, because an app such as an editor goes on until its last one is closed.
    if windows.iter().filter(|window| ask_to_close(**window)).count() == 0 { return Outcome::Failed { reason: Reason::NotResponding } }
    let deadline = Instant::now() + patience;
    while Instant::now() < deadline {
        std::thread::sleep(Duration::from_millis(200));
        if started_at(app.pid) != Some(app.started_at) { return closed(&family, HELPERS_END) }
    }
    Outcome::Skipped { reason: Reason::StillOpen }
}

/// Helpers usually end a moment after their app.
const HELPERS_END: Duration = Duration::from_secs(5);

/// The app itself is gone. Its helpers may go on, and then their memory did not come back.
fn closed(family: &[Node], patience: Duration) -> Outcome {
    let deadline = Instant::now() + patience;
    loop {
        // An unread list counts as running: unknown is not "ended".
        let (freed, count) = nodes().map_or((0, family.len()), |now| ended(family, &now));
        if count == 0 || Instant::now() >= deadline {
            return Outcome::Done { freed, note: (count > 0).then_some(Note::HelpersRunning { count }) };
        }
        std::thread::sleep(Duration::from_millis(200));
    }
}

/// The memory of those that ended, and how many still run.
fn ended(family: &[Node], now: &[Node]) -> (i64, usize) {
    let running: HashSet<(u32, u64)> = now.iter().map(|node| (node.pid, node.started_at)).collect();
    let (left, gone): (Vec<&Node>, Vec<&Node>) = family.iter().partition(|node| running.contains(&(node.pid, node.started_at)));
    (gone.iter().map(|node| node.memory).sum(), left.len())
}

fn is_off_limits(node: &Node) -> bool { node.pid == std::process::id() || OFF_LIMITS.contains(&node.name.as_str()) }

/// Asks every window of the apps in the folder to close, the normal way, and waits until nothing
/// from the folder runs any more. Returns why it is still there, or None. Never forces a process.
/// Call it only from the plan, after the user confirmed.
pub fn close_all(folder: &Path, patience: Duration) -> Option<Reason> {
    let Some(now) = nodes() else { return Some(Reason::ProgramsUnknown) };
    let asking = match closable(&now, folder, &windows_of_apps()) {
        Ok(Some(asking)) => asking,
        Ok(None) => return None,
        Err(reason) => return Some(reason),
    };
    let owners: HashSet<u32> = asking.iter().map(|(_, pid)| *pid).collect();
    for (window, _) in &asking { let _ = ask_to_close(*window); }
    let deadline = Instant::now() + patience;
    loop {
        // An unread list counts as running: unknown is not "closed".
        let is_running = nodes().is_none_or(|current| !from_folder(&current, folder).is_empty());
        if !is_running { return None }
        if Instant::now() >= deadline { break }
        std::thread::sleep(Duration::from_millis(200));
    }
    let owner_runs = nodes().is_some_and(|current| current.iter().any(|node| owners.contains(&node.pid)));
    Some(if owner_runs { Reason::StillOpen } else { Reason::StillRunning })
}

/// The windows to ask, each with the process that owns it, or why nothing can be closed.
/// `Ok(None)` when nothing from the folder runs at all. Closes nothing.
fn closable(nodes: &[Node], folder: &Path, windows: &[(isize, u32)]) -> Result<Option<Vec<(isize, u32)>>, Reason> {
    let mine = from_folder(nodes, folder);
    if mine.is_empty() { return Ok(None) }
    if mine.iter().copied().any(is_off_limits) { return Err(Reason::OffLimits) }
    let pids: HashSet<u32> = mine.iter().map(|node| node.pid).collect();
    let asking: Vec<(isize, u32)> = windows.iter().filter(|(_, pid)| pids.contains(pid)).copied().collect();
    if asking.is_empty() { return Err(Reason::StillRunning) }
    let owners: HashSet<u32> = asking.iter().map(|(_, pid)| *pid).collect();
    if loads(&owners, nodes).values().any(|(_, program)| program.is_some()) { return Err(Reason::ProgramRunning) }
    Ok(Some(asking))
}

/// The processes whose own program lies in the folder.
fn from_folder<'a>(nodes: &'a [Node], folder: &Path) -> Vec<&'a Node> {
    let folder = real(folder);
    nodes.iter().filter(|node| node.program.as_ref().is_some_and(|program| is_inside(&real(program), &folder))).collect()
}

/// Every process with the nearest app above it. Those below no app are left out.
fn owned<'a>(apps: &HashSet<u32>, nodes: &'a [Node]) -> Vec<(&'a Node, &'a Node)> {
    let by_pid: HashMap<u32, &Node> = nodes.iter().map(|node| (node.pid, node)).collect();
    nodes.iter().filter_map(|node| {
        let mut current = Some(node);
        for _ in 0..64 {
            if current.is_none_or(|node| apps.contains(&node.pid)) { break }
            current = current.and_then(|node| parent(node, &by_pid));
        }
        Some((current.filter(|node| apps.contains(&node.pid))?, node))
    }).collect()
}

/// A parent that started later only got the pid of the real one.
fn parent<'a>(node: &Node, by_pid: &HashMap<u32, &'a Node>) -> Option<&'a Node> {
    node.parent.and_then(|pid| by_pid.get(&pid).copied()).filter(|parent| parent.started_at <= node.started_at)
}

/// What each app and its helpers hold in memory, and the most telling program in it.
fn loads(apps: &HashSet<u32>, nodes: &[Node]) -> HashMap<u32, (i64, Option<String>)> {
    let by_pid: HashMap<u32, &Node> = nodes.iter().map(|node| (node.pid, node)).collect();
    let mut loads: HashMap<u32, (i64, Option<String>)> = HashMap::new();
    for (owner, node) in owned(apps, nodes) {
        let load = loads.entry(owner.pid).or_default();
        load.0 += node.memory;
        // A terminal can also start a program without a shell, such as wsl or ssh.
        let is_program = node.name == "claude" || parent(node, &by_pid).is_some_and(|parent| is_shell(&parent.name) || parent.name == "windowsterminal") && !is_shell(&node.name);
        if node.pid != owner.pid && is_program && load.1.as_deref() != Some("claude") { load.1 = Some(node.name.clone()) }
    }
    loads
}

fn nodes() -> Option<Vec<Node>> {
    let mut system = System::new().ok()?;
    let what = ProcessRefreshKind::nothing().with_exe(UpdateKind::Always).with_memory().without_tasks();
    system.refresh_processes_specifics(ProcessesToUpdate::All, true, what);
    let nodes: Vec<Node> = system.processes().values().map(|process| {
        let name = process.name().to_string_lossy().to_lowercase();
        Node {
            pid: process.pid().as_u32(),
            parent: process.parent().map(|pid| pid.as_u32()),
            started_at: process.start_time(),
            name: name.strip_suffix(".exe").unwrap_or(&name).to_string(),
            program: process.exe().map(PathBuf::from),
            memory: in_memory(process),
        }
    }).collect();
    (!nodes.is_empty()).then_some(nodes)
}

/// On Windows, what a process holds in memory also counts files it shares with others, and what is its own also counts
/// the part in the page file. Closing it gives back neither, so the smaller of the two comes closest.
fn in_memory(process: &sysinfo::Process) -> i64 {
    if cfg!(windows) { process.memory().min(process.virtual_memory()) as i64 } else { process.memory() as i64 }
}

fn started_at(pid: u32) -> Option<u64> {
    let mut system = System::new().ok()?;
    let pid = sysinfo::Pid::from_u32(pid);
    system.refresh_processes_specifics(ProcessesToUpdate::Some(&[pid]), true, ProcessRefreshKind::nothing().without_tasks());
    system.process(pid).map(|process| process.start_time())
}

/// "Google Chrome", from the program file itself, or else the name of the file.
fn title(node: &Node) -> String {
    // The list is made every few seconds, and the file only changes with an update.
    type Known = HashMap<(PathBuf, Option<std::time::SystemTime>), Option<String>>;
    static KNOWN: std::sync::Mutex<Option<Known>> = std::sync::Mutex::new(None);
    let described = node.program.as_deref().and_then(|program| {
        let key = (program.to_path_buf(), std::fs::metadata(program).and_then(|meta| meta.modified()).ok());
        let Ok(mut known) = KNOWN.lock() else { return described(program, FileText::Description) };
        known.get_or_insert_default().entry(key).or_insert_with(|| described(program, FileText::Description)).clone()
    });
    described.unwrap_or_else(|| {
        let mut letters = node.name.chars();
        letters.next().map_or_else(|| "?".into(), |first| first.to_uppercase().chain(letters).collect())
    })
}

/// The app the user is working in now.
#[cfg(windows)]
pub fn front() -> Option<u32> {
    use windows::Win32::UI::WindowsAndMessaging::{GetForegroundWindow, GetWindowThreadProcessId};
    let mut pid = 0;
    // SAFETY: both take any window handle, also one that is gone, and `pid` outlives the call.
    unsafe { GetWindowThreadProcessId(GetForegroundWindow(), Some(&mut pid)) };
    (pid != 0).then_some(pid)
}

/// Windows a user would see in the taskbar, each with its process.
#[cfg(windows)]
fn windows_of_apps() -> Vec<(isize, u32)> {
    use windows::core::BOOL;
    use windows::Win32::Foundation::{HWND, LPARAM};
    use windows::Win32::Graphics::Dwm::{DwmGetWindowAttribute, DWMWA_CLOAKED};
    use windows::Win32::UI::WindowsAndMessaging::{EnumWindows, GetWindow, GetWindowLongW, GetWindowTextLengthW, GetWindowThreadProcessId, IsWindowVisible, GWL_EXSTYLE, GW_OWNER, WS_EX_TOOLWINDOW};

    unsafe extern "system" fn add(window: HWND, list: LPARAM) -> BOOL {
        // SAFETY: `list` is the vector below, which outlives EnumWindows; the rest takes any window handle.
        unsafe {
            let is_tool = GetWindowLongW(window, GWL_EXSTYLE) as u32 & WS_EX_TOOLWINDOW.0 != 0;
            let has_owner = GetWindow(window, GW_OWNER).is_ok_and(|owner| !owner.is_invalid());
            if IsWindowVisible(window).as_bool() && !is_tool && !has_owner && GetWindowTextLengthW(window) > 0 {
                // Store apps that sleep keep a window that is "visible" but not shown.
                let mut cloaked = 0u32;
                let _ = DwmGetWindowAttribute(window, DWMWA_CLOAKED, (&raw mut cloaked).cast(), size_of::<u32>() as u32);
                let mut pid = 0;
                GetWindowThreadProcessId(window, Some(&mut pid));
                if cloaked == 0 && pid != 0 { (*(list.0 as *mut Vec<(isize, u32)>)).push((window.0 as isize, pid)) }
            }
        }
        true.into()
    }

    let mut list: Vec<(isize, u32)> = vec![];
    // SAFETY: `add` gets the only pointer to `list`, and only during this call.
    let _ = unsafe { EnumWindows(Some(add), LPARAM(&raw mut list as isize)) };
    list
}

#[cfg(windows)]
fn ask_to_close(window: isize) -> bool {
    use windows::Win32::Foundation::{HWND, LPARAM, WPARAM};
    use windows::Win32::UI::WindowsAndMessaging::{PostMessageW, WM_CLOSE};
    // SAFETY: a message without pointers, to a handle that may be gone, which Windows answers with an error.
    unsafe { PostMessageW(Some(HWND(window as *mut _)), WM_CLOSE, WPARAM(0), LPARAM(0)) }.is_ok()
}

/// What a program file says about itself.
#[derive(Clone, Copy)]
pub(crate) enum FileText { Description, Company }

pub(crate) fn described(program: &Path, which: FileText) -> Option<String> {
    let name = match which { FileText::Description => "FileDescription", FileText::Company => "CompanyName" };
    file_text(program, name).map(|text| text.trim().to_string()).filter(|text| !text.is_empty())
}

#[cfg(windows)]
fn file_text(program: &Path, which: &str) -> Option<String> {
    use windows::core::{w, HSTRING};
    use windows::Win32::Storage::FileSystem::{GetFileVersionInfoSizeW, GetFileVersionInfoW, VerQueryValueW};
    let file = HSTRING::from(program);
    // SAFETY: the buffer has the size Windows asked for, and what VerQueryValueW points to lies inside it and is copied before it goes.
    unsafe {
        let size = GetFileVersionInfoSizeW(&file, None);
        if size == 0 { return None }
        let mut info = vec![0u8; size as usize];
        GetFileVersionInfoW(&file, None, size, info.as_mut_ptr().cast()).ok()?;
        let (mut found, mut length) = (std::ptr::null_mut(), 0u32);
        // The first language and code page the file was made with: two 16-bit numbers.
        if !VerQueryValueW(info.as_ptr().cast(), w!("\\VarFileInfo\\Translation"), &mut found, &mut length).as_bool() || length < 4 { return None }
        let (language, page) = (found.cast::<u16>().read_unaligned(), found.cast::<u16>().add(1).read_unaligned());
        let name = HSTRING::from(format!("\\StringFileInfo\\{language:04x}{page:04x}\\{which}"));
        if !VerQueryValueW(info.as_ptr().cast(), &name, &mut found, &mut length).as_bool() || length == 0 { return None }
        let text = std::slice::from_raw_parts(found.cast::<u16>(), length as usize);
        Some(String::from_utf16_lossy(text).trim_end_matches('\0').to_string())
    }
}

// Elsewhere there are no such windows; the core is built there to run its other tests.
#[cfg(not(windows))]
pub fn front() -> Option<u32> { None }
#[cfg(not(windows))]
fn windows_of_apps() -> Vec<(isize, u32)> { vec![] }
#[cfg(not(windows))]
fn ask_to_close(_: isize) -> bool { false }
#[cfg(not(windows))]
fn file_text(_: &Path, _: &str) -> Option<String> { None }

#[cfg(test)]
mod tests {
    use super::*;

    fn node(pid: u32, parent: u32, started_at: u64, name: &str) -> Node {
        Node { pid, parent: Some(parent), started_at, name: name.into(), program: None, memory: 10 }
    }

    #[test]
    fn helpers_and_programs_belong_to_the_nearest_app() {
        let nodes = [node(1, 0, 1, "explorer"), node(2, 1, 2, "windowsterminal"), node(3, 2, 3, "powershell"), node(4, 3, 4, "node"), node(5, 4, 5, "esbuild"),
                     node(6, 1, 3, "chrome"), node(7, 6, 4, "chrome"),
                     // Its parent is gone and chrome was given the same pid later.
                     node(8, 6, 1, "updater")];
        let loads = loads(&HashSet::from([2, 6]), &nodes);
        assert_eq!(loads[&2], (40, Some("node".into())));
        assert_eq!(loads[&6], (20, None));
        assert_eq!(loads.len(), 2);
    }

    #[test]
    fn an_empty_terminal_can_be_closed_and_one_with_wsl_cannot() {
        let mut nodes = vec![node(1, 0, 1, "windowsterminal"), node(2, 1, 2, "openconsole"), node(3, 1, 2, "powershell"), node(4, 3, 3, "conhost")];
        assert_eq!(loads(&HashSet::from([1]), &nodes)[&1].1, None);
        nodes.push(node(5, 1, 3, "wsl"));
        assert_eq!(loads(&HashSet::from([1]), &nodes)[&1].1, Some("wsl".into()));
    }

    fn made(name: &str) -> PathBuf {
        let path = std::env::temp_dir().join(format!("prune-apps-{}-{name}", std::process::id()));
        std::fs::create_dir_all(&path).unwrap();
        path
    }

    fn own(pid: u32, folder: &Path) -> Node {
        let program = folder.join(format!("{pid}.exe"));
        std::fs::write(&program, "x").unwrap();
        Node { pid, parent: None, started_at: 1, name: "app".into(), program: Some(program), memory: 1 }
    }

    #[test]
    fn nothing_from_the_folder_is_already_closed() {
        let closed = made("closed");
        let elsewhere = made("elsewhere");
        assert_eq!(closable(&[], &closed, &[]), Ok(None));
        assert_eq!(closable(&[own(100, &elsewhere)], &closed, &[]), Ok(None));
        std::fs::remove_dir_all(closed).unwrap();
        std::fs::remove_dir_all(elsewhere).unwrap();
    }

    #[test]
    fn helpers_that_go_on_give_no_memory_back() {
        let family = [node(1, 0, 1, "chat"), node(2, 1, 2, "chat"), node(3, 1, 2, "chat")];
        // The last one's pid went to another program.
        let now = [node(2, 1, 2, "chat"), node(3, 9, 7, "other")];
        assert_eq!(ended(&family, &now), (20, 1));
        assert_eq!(ended(&family, &[]), (30, 0));
        // An app started by another one is not its helper.
        let nodes = [node(1, 0, 1, "chat"), node(2, 1, 2, "chat"), node(3, 1, 3, "chrome")];
        let of_chat = owned(&HashSet::from([1, 3]), &nodes).into_iter().filter(|(owner, _)| owner.pid == 1).count();
        assert_eq!(of_chat, 2);
    }

    #[test]
    fn nothing_is_asked_to_close_when_it_must_not_or_cannot_be() {
        let refused = made("refused");
        assert_eq!(closable(&[Node { name: "explorer".into(), ..own(100, &refused) }], &refused, &[(42, 100)]), Err(Reason::OffLimits));
        assert_eq!(closable(&[own(std::process::id(), &refused)], &refused, &[(42, std::process::id())]), Err(Reason::OffLimits));
        assert_eq!(closable(&[own(100, &refused)], &refused, &[]), Err(Reason::StillRunning));
        let shell = Node { pid: 200, parent: Some(100), started_at: 2, name: "powershell".into(), program: None, memory: 1 };
        let program = Node { pid: 201, parent: Some(200), started_at: 3, name: "node".into(), program: None, memory: 1 };
        assert_eq!(closable(&[own(100, &refused), shell, program], &refused, &[(42, 100)]), Err(Reason::ProgramRunning));
        std::fs::remove_dir_all(refused).unwrap();
    }

    #[test]
    fn every_window_of_the_folder_is_asked_to_close() {
        let open = made("windows");
        let nodes = [own(100, &open), own(101, &open), Node { pid: 300, parent: None, started_at: 1, name: "other".into(), program: None, memory: 1 }];
        assert_eq!(closable(&nodes, &open, &[(42, 100), (43, 101), (44, 300)]), Ok(Some(vec![(42, 100), (43, 101)])));
        std::fs::remove_dir_all(open).unwrap();
    }

    #[cfg(windows)]
    mod with_windows {
        use super::super::*;

        /// A window of our own to close. With `stays`, it refuses, like an app that asks about unsaved work.
        fn window(name: &str, stays: bool) -> (std::process::Child, OpenApp) {
            let refuse = if stays { "$f.add_FormClosing({ $_.Cancel = $true });" } else { "" };
            let script = format!("Add-Type -AssemblyName System.Windows.Forms; $f = New-Object Windows.Forms.Form; $f.Text = '{name}'; {refuse} [void]$f.ShowDialog()");
            let mut child = crate::shell::command("powershell").args(["-NoProfile", "-Command", &script]).spawn().unwrap();
            for _ in 0..150 {
                std::thread::sleep(Duration::from_millis(200));
                if let Some(app) = open_apps().unwrap().into_iter().find(|app| app.pid == child.id()) { return (child, app) }
            }
            let _ = child.kill();
            let _ = child.wait();
            panic!("the window never came");
        }

        #[test]
        fn closes_an_app_the_normal_way() {
            let (mut child, app) = window("Prune test", false);
            assert!(app.memory > 0 && app.name.contains("PowerShell"), "{app:?}");
            let other = OpenApp { started_at: app.started_at + 1, ..app.clone() };
            assert_eq!(close(&other, Duration::from_secs(1)), Outcome::Skipped { reason: Reason::AlreadyClosed });
            assert!(matches!(close(&app, Duration::from_secs(20)), Outcome::Done { .. }));
            assert!(child.wait().unwrap().success());
            assert_eq!(close(&app, Duration::from_secs(1)), Outcome::Skipped { reason: Reason::AlreadyClosed });
        }

        #[test]
        fn never_forces_an_app_that_wants_to_stay() {
            let (mut child, app) = window("Prune test that stays", true);
            let outcome = close(&app, Duration::from_secs(3));
            let is_running = child.try_wait().unwrap().is_none();
            child.kill().unwrap();
            child.wait().unwrap();
            assert_eq!(outcome, Outcome::Skipped { reason: Reason::StillOpen });
            assert!(is_running);
        }

        #[test]
        fn leaves_the_desktop_alone() {
            assert!(open_apps().unwrap().iter().all(|app| app.pid != std::process::id() && !app.name.to_lowercase().contains("explorer")));
        }
    }
}
