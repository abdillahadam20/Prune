//! The Work screen: one task's page, its pull requests, and opening a task on this PC. The window
//! only names things; whether they were in the last scan or the last answer is checked here.

use crate::git::background;
use crate::{browser, Scan, Scanned};
use prune_core::pull_requests::{self, OwnPullRequest, Problem, PullRequest};
use prune_core::work::{now, WorkCategory};
use prune_core::work_details::{self, WorkDetails};
use prune_core::open_in::{self, Homes, Tool};
use prune_core::shell::start;
use prune_core::{folder_picker, folders, paths};
use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};
#[cfg(not(target_os = "linux"))]
use std::process::Command;
use tauri::State;

#[derive(Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct TaskPull { path: PathBuf, pull_request: Option<PullRequest>, category: WorkCategory }

/// Every task as it is with, or without, what GitHub told.
#[derive(Serialize)]
pub struct Pulls {
    tasks: Vec<TaskPull>,
    /// None when no account could answer. The list on screen then stays.
    own: Option<Vec<OwnPullRequest>>,
    problem: Option<Problem>,
}

fn same(one: &Path, other: &Path) -> bool { paths::key(one) == paths::key(other) }

impl Scan {
    fn attach(&mut self, find: impl Fn(&Path) -> Option<PullRequest>) -> Vec<TaskPull> {
        let now = now();
        self.items.iter_mut().map(|item| {
            item.pull_request = find(&item.worktree.path);
            TaskPull { path: item.worktree.path.clone(), pull_request: item.pull_request.clone(), category: item.category(now) }
        }).collect()
    }

    fn named(&self, url: &str) -> bool {
        url.starts_with("https://") && (self.own_pages.iter().any(|page| page == url)
            || self.items.iter().any(|item| item.pull_request.as_ref().is_some_and(|pull| pull.url == url)))
    }

    fn serves(&self, port: u16) -> bool { self.items.iter().flat_map(|item| &item.servers).any(|server| server.ports.contains(&port)) }

    fn holds(&self, path: &Path) -> bool {
        self.items.iter().any(|item| same(&item.worktree.path, path)) || self.folders.iter().any(|folder| same(&folder.path, path))
    }
}

/// Only reads.
#[tauri::command]
pub async fn work_details(scanned: State<'_, Scanned>, path: PathBuf) -> Result<WorkDetails, String> {
    let item = scanned.read()?.items.iter().find(|item| same(&item.worktree.path, &path)).cloned().ok_or("that task was not in the last scan")?;
    background(move || work_details::details(&item)).await
}

/// Asks GitHub through its own tool. The window calls this only when the user switched it on.
#[tauri::command]
pub async fn load_pull_requests(scanned: State<'_, Scanned>) -> Result<Pulls, String> {
    let items = scanned.read()?.items.clone();
    let ((found, trouble), (own, own_trouble)) = background(move || std::thread::scope(|scope| {
        let own = scope.spawn(|| pull_requests::own(now()));
        (pull_requests::of_tasks(&items), own.join().unwrap_or_default())
    })).await?;
    let mut scan = scanned.read()?;
    if let Some(own) = &own { scan.own_pages = own.iter().map(|pull| pull.url.clone()).collect() }
    let tasks = scan.attach(|path| found.get(path).cloned());
    Ok(Pulls { tasks, own, problem: trouble.or(own_trouble) })
}

/// Switched off: nothing GitHub told counts any more.
#[tauri::command]
pub fn forget_pull_requests(scanned: State<'_, Scanned>) -> Result<Pulls, String> {
    let mut scan = scanned.read()?;
    scan.own_pages.clear();
    Ok(Pulls { tasks: scan.attach(|_| None), own: None, problem: None })
}

#[tauri::command]
pub async fn open_pull_request(scanned: State<'_, Scanned>, url: String) -> Result<(), String> {
    if !scanned.read()?.named(&url) { return Err("that page was not in the last answer".into()) }
    background(move || browser::open(&url)).await?
}

#[derive(Clone, Copy, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Opening {
    Folder,
    Terminal,
    /// Shown in its folder and never started, because the newest file may be a program.
    NewestFile,
}

#[tauri::command]
pub async fn open_work(scanned: State<'_, Scanned>, path: PathBuf, with: Opening) -> Result<(), String> {
    let newest = {
        let scan = scanned.read()?;
        if !scan.holds(&path) { return Err("that folder was not in the last scan".into()) }
        scan.folders.iter().find(|folder| same(&folder.path, &path)).map(folders::FolderWork::newest_file)
    };
    background(move || {
        if !path.is_dir() { return Err("that folder is gone".into()) }
        match with {
            Opening::Folder => show_folder(&path),
            Opening::Terminal => terminal(&path),
            Opening::NewestFile => show_file(&newest.ok_or("no file to show")?),
        }
    }).await?
}

/// The page of a server that the last scan found, on this PC.
#[tauri::command]
pub async fn open_server(scanned: State<'_, Scanned>, port: u16) -> Result<(), String> {
    if !scanned.read()?.serves(port) { return Err("that server was not in the last scan".into()) }
    background(move || browser::open(&format!("http://localhost:{port}"))).await?
}

/// Git apps and editors on this PC.
#[tauri::command]
pub async fn tools() -> Result<Vec<Tool>, String> { background(|| open_in::installed(&Homes::of_this_user())).await }

#[tauri::command]
pub async fn open_with(scanned: State<'_, Scanned>, path: PathBuf, tool: String) -> Result<(), String> {
    if !scanned.read()?.holds(&path) { return Err("that folder was not in the last scan".into()) }
    background(move || {
        if !path.is_dir() { return Err("that folder is gone".into()) }
        start(&mut open_in::open(&tool, &path, &Homes::of_this_user()).ok_or("that app is not installed")?)
    }).await?
}

/// Empty when the user cancels.
#[tauri::command]
pub async fn choose_folders(title: String, button: String) -> Result<Vec<PathBuf>, String> {
    background(move || folder_picker::pick(&title, &button)).await?.ok_or_else(|| "the window for choosing folders did not open".into())
}

#[cfg(windows)]
pub use on_windows::{show_file, show_folder};
#[cfg(windows)]
use on_windows::terminal;
#[cfg(windows)]
mod on_windows {
    use super::{start, Command, Path};
    use std::os::windows::process::CommandExt;

    /// Explorer opens the Documents folder instead when a path has '/' in it.
    fn quoted(path: &Path) -> String { format!("\"{}\"", path.to_string_lossy().replace('/', "\\")) }

    /// Its own way of reading quotes, which the usual quoting breaks.
    fn explorer(words: String) -> Result<(), String> { start(prune_core::shell::command("explorer").raw_arg(words)) }

    pub fn show_folder(path: &Path) -> Result<(), String> { explorer(quoted(path)) }
    pub fn show_file(path: &Path) -> Result<(), String> { explorer(format!("/select,{}", quoted(path))) }

    pub fn terminal(path: &Path) -> Result<(), String> {
        const CREATE_NEW_CONSOLE: u32 = 0x10;
        start(Command::new("powershell").arg("-NoLogo").current_dir(path).creation_flags(CREATE_NEW_CONSOLE))
    }
}

#[cfg(target_os = "linux")]
pub use on_linux::{show_file, show_folder};
#[cfg(target_os = "linux")]
use on_linux::terminal;
#[cfg(target_os = "linux")]
mod on_linux {
    use super::{start, Path};
    use prune_core::shell::command;
    use std::process::Stdio;

    pub fn show_folder(path: &Path) -> Result<(), String> { start(command("xdg-open").arg(path)) }

    /// Asks the file manager to point at the file. One that cannot do that shows the folder it is in.
    pub fn show_file(path: &Path) -> Result<(), String> {
        let is_shown = command("dbus-send").args(["--session", "--print-reply", "--reply-timeout=5000", "--dest=org.freedesktop.FileManager1", "/org/freedesktop/FileManager1", "org.freedesktop.FileManager1.ShowItems"])
            .arg(format!("array:string:{}", prune_core::paths::address(path))).arg("string:")
            .stdout(Stdio::null()).stderr(Stdio::null()).status().is_ok_and(|status| status.success());
        if is_shown { Ok(()) } else { show_folder(path.parent().ok_or("no folder to show")?) }
    }

    /// The one the user chose where the system knows that, and otherwise the first that is there.
    pub fn terminal(path: &Path) -> Result<(), String> {
        let known = ["x-terminal-emulator", "ptyxis", "gnome-terminal", "kgx", "konsole", "xfce4-terminal", "mate-terminal", "alacritty", "kitty", "xterm"];
        let is_open = known.iter().any(|program| start(command(program).current_dir(path)).is_ok());
        if is_open { Ok(()) } else { Err("no terminal found".into()) }
    }
}

/// For trying the app on a Mac.
#[cfg(not(any(windows, target_os = "linux")))]
fn opened(words: &[&str], path: &Path) -> Result<(), String> { start(Command::new("open").args(words).arg(path)) }
#[cfg(not(any(windows, target_os = "linux")))]
pub fn show_folder(path: &Path) -> Result<(), String> { opened(&[], path) }
#[cfg(not(any(windows, target_os = "linux")))]
pub fn show_file(path: &Path) -> Result<(), String> { opened(&["-R"], path) }
#[cfg(not(any(windows, target_os = "linux")))]
fn terminal(path: &Path) -> Result<(), String> { opened(&["-a", "Terminal"], path) }

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn opens_only_what_the_last_scan_or_answer_named() {
        let mut scan = Scan { own_pages: vec!["https://github.com/dina/shop/pull/7".into(), "file:///etc/hosts".into()], ..Scan::default() };
        assert!(scan.named("https://github.com/dina/shop/pull/7"));
        assert!(!scan.named("https://github.com/dina/shop/pull/8"));
        assert!(!scan.named("file:///etc/hosts"));
        assert!(!scan.holds(Path::new("/home/dina/Notes")));
        let file = folders::RecentFile { path: "a/b.txt".into(), changed_at: 1 };
        scan.folders.push(folders::FolderWork { path: "/home/dina/Notes".into(), is_loose: false, files: vec![], latest: file, bytes: 1 });
        assert!(scan.holds(Path::new("/home/dina/Notes")));
        assert!(!scan.holds(Path::new("/home/dina")));
        assert!(!scan.serves(3000));
    }
}
