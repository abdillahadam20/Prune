//! Folders someone worked in lately, for people and projects without git. Only reads.

use crate::folder_size::FolderSize;
use crate::paths::{self, is_cloud, is_hidden, is_link};
use serde::Serialize;
use std::cmp::Reverse;
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct RecentFile {
    /// Relative to the folder, with '/'.
    pub path: String,
    /// Seconds since 1970.
    pub changed_at: i64,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FolderWork {
    pub path: PathBuf,
    /// Files lying directly in a place such as the Desktop, instead of a folder of their own.
    pub is_loose: bool,
    /// Changed within `RECENT`, newest first.
    pub files: Vec<RecentFile>,
    /// The newest file, however old.
    pub latest: RecentFile,
    pub bytes: i64,
}

impl FolderWork {
    pub fn newest_file(&self) -> PathBuf { self.path.join(&self.latest.path) }
}

const RECENT: i64 = 30 * 24 * 3600;
/// Keeps one huge folder from holding up the scan.
const ENTRY_LIMIT: usize = 200_000;
const SKIPPED: &[&str] = &["node_modules", "venv", "__pycache__"];

/// Where people keep work, and whether files lying loose in it count: those in Downloads were downloaded, not worked on.
#[derive(Clone, Debug, PartialEq)]
pub struct Place { pub path: PathBuf, pub counts_loose: bool }

/// Desktop, Documents and Downloads, wherever they are: OneDrive and people move them.
#[cfg(windows)]
pub fn places() -> Vec<Place> {
    use windows::Win32::System::Com::CoTaskMemFree;
    use windows::Win32::UI::Shell::{FOLDERID_Desktop, FOLDERID_Documents, FOLDERID_Downloads, SHGetKnownFolderPath, KF_FLAG_DEFAULT};
    [(FOLDERID_Desktop, true), (FOLDERID_Documents, true), (FOLDERID_Downloads, false)].into_iter().filter_map(|(id, counts_loose)| {
        // SAFETY: Windows hands over a text of its own, which is copied and then given back once.
        let path = unsafe {
            let text = SHGetKnownFolderPath(&id, KF_FLAG_DEFAULT, None).ok()?;
            let path = text.to_string();
            CoTaskMemFree(Some(text.0 as *const _));
            path.ok()?
        };
        Some(Place { path: path.into(), counts_loose })
    }).collect()
}

#[cfg(not(windows))]
pub fn places() -> Vec<Place> {
    let Some(home) = std::env::home_dir() else { return vec![] };
    [("XDG_DESKTOP_DIR", "Desktop", true), ("XDG_DOCUMENTS_DIR", "Documents", true), ("XDG_DOWNLOAD_DIR", "Downloads", false)]
        .map(|(name, usual, counts_loose)| Place { path: crate::desktop::own_folder(name, usual, &home), counts_loose }).into()
}

/// Looks one level into each place. Folders that hold or sit in a repo are left out:
/// their work is already listed as tasks.
pub fn recent(places: &[Place], repos: &[PathBuf], now: i64) -> Vec<FolderWork> {
    let taken: Vec<String> = repos.iter().map(|repo| paths::key(&paths::real(repo))).collect();
    let mut found = vec![];
    for place in places {
        let counts_loose = place.counts_loose;
        // Shown and opened as Windows names it; the full name is only for comparing.
        let place = &place.path;
        if taken.contains(&paths::key(&paths::real(place))) {
            continue;
        }
        let children = children(place);
        if counts_loose {
            if let Some(work) = loose(place, &children, now) {
                found.push(work);
            }
        }
        for child in children.iter().filter(|child| is_plain_folder(child) && !is_in_cloud(child)) {
            if SKIPPED.iter().any(|name| child.file_name().is_some_and(|own| own == *name)) {
                continue;
            }
            let full = paths::real(child);
            let inside = repos.iter().any(|repo| paths::is_inside(&paths::real(repo), &full));
            if !inside {
                if let Some(work) = folder(child, now) {
                    found.push(work);
                }
            }
        }
    }
    found.retain(|work| !work.files.is_empty());
    found.sort_by_key(|work| Reverse(work.latest.changed_at));
    found
}

/// A folder the user asked Prune to check, with what was found in it.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ChosenFolder {
    pub path: PathBuf,
    /// False when it was moved, deleted, or sits on a disk that is not connected.
    pub is_reachable: bool,
    /// The git projects inside. Their worktrees are listed as tasks.
    pub repos: Vec<PathBuf>,
    /// Everything that is not under git, old work included.
    pub folders: Vec<FolderWork>,
}

/// Windows, installed programs and what they store. Nobody's work, whatever folder is chosen.
pub fn off_limits() -> Vec<PathBuf> {
    if cfg!(target_os = "linux") {
        let system = ["/bin", "/boot", "/dev", "/etc", "/lib", "/lib32", "/lib64", "/opt", "/proc", "/root", "/run/lock", "/run/systemd", "/run/user", "/sbin", "/snap", "/sys", "/usr", "/var", "/nix"].map(PathBuf::from);
        let own = std::env::home_dir().into_iter().flat_map(|home| [".cache", ".config", ".local", ".var", "snap"].map(|name| home.join(name)));
        return system.into_iter().chain(own).collect();
    }
    ["SystemRoot", "ProgramFiles", "ProgramFiles(x86)", "ProgramW6432", "ProgramData", "APPDATA", "LOCALAPPDATA"].iter()
        .filter_map(std::env::var_os).map(PathBuf::from).collect()
}

/// Looks at one folder the user chose: every folder directly inside is one piece of work, except where git is.
pub fn chosen(root: &Path, repos: &[PathBuf], off_limits: &[PathBuf], now: i64) -> ChosenFolder {
    let mut found = ChosenFolder { path: root.to_path_buf(), is_reachable: is_plain_folder(root), repos: vec![], folders: vec![] };
    if !found.is_reachable { return found }
    let here = paths::real(root);
    found.repos = repos.iter().filter(|repo| paths::is_inside(&paths::real(repo), &here)).cloned().collect();
    let off_limits: Vec<PathBuf> = off_limits.iter().map(|path| paths::real(path)).collect();
    if has_git(root) || off_limits.iter().any(|place| paths::is_inside(&here, place)) { return found }

    let children = children(root);
    found.folders.extend(loose(root, &children, now));
    for child in children.iter().filter(|child| is_plain_folder(child) && !is_in_cloud(child) && !has_git(child)) {
        if SKIPPED.iter().any(|name| child.file_name().is_some_and(|own| own == *name)) { continue }
        let full = paths::real(child);
        // Also when it only holds such a place: C:\Users holds everyone's AppData.
        let is_off = off_limits.iter().any(|place| paths::is_inside(place, &full) || paths::is_inside(&full, place));
        if is_off || found.repos.iter().any(|repo| paths::is_inside(&paths::real(repo), &full)) { continue }
        found.folders.extend(folder(child, now));
    }
    found.folders.sort_by_key(|work| Reverse(work.latest.changed_at));
    found
}

/// A `.git` file marks a linked worktree, which its own project already lists.
fn has_git(folder: &Path) -> bool { std::fs::symlink_metadata(folder.join(".git")).is_ok() }

/// The same work as it is now; None when it is empty or gone.
pub fn again(work: &FolderWork, now: i64) -> Option<FolderWork> {
    if work.is_loose { loose(&work.path, &children(&work.path), now) } else { folder(&work.path, now) }
}

/// Everything lying directly in a place, without its folders, links and hidden files.
pub fn loose_files(place: &Path) -> Vec<PathBuf> {
    children(place).into_iter().filter(|child| std::fs::symlink_metadata(child).is_ok_and(|meta| meta.is_file() && !is_link(&meta))).collect()
}

/// A `.git` anywhere inside, however deep. A folder that cannot be read counts as holding one: unknown is not "safe".
pub fn holds_git(folder: &Path) -> bool {
    let mut waiting = vec![folder.to_path_buf()];
    while let Some(folder) = waiting.pop() {
        let Ok(entries) = std::fs::read_dir(&folder) else { return true };
        for entry in entries {
            let Ok(entry) = entry else { return true };
            if entry.file_name().eq_ignore_ascii_case(".git") { return true }
            let Ok(meta) = entry.metadata() else { return true };
            if is_cloud(&meta) && meta.is_dir() { return true }
            if meta.is_dir() && !is_link(&meta) { waiting.push(entry.path()) }
        }
    }
    false
}

fn folder(path: &Path, now: i64) -> Option<FolderWork> {
    let mut files = vec![];
    let mut seen = 0;
    let mut waiting = vec![(path.to_path_buf(), String::new())];
    'walk: while let Some((dir, prefix)) = waiting.pop() {
        let Ok(entries) = std::fs::read_dir(&dir) else { continue };
        let mut entries: Vec<_> = entries.flatten().collect();
        entries.sort_by_key(|entry| entry.file_name());
        for entry in entries {
            seen += 1;
            if seen > ENTRY_LIMIT {
                break 'walk;
            }
            let name = entry.file_name().to_string_lossy().into_owned();
            if name.starts_with('.') || SKIPPED.contains(&name.as_str()) {
                continue;
            }
            let relative = if prefix.is_empty() { name.clone() } else { format!("{prefix}/{name}") };
            let Ok(meta) = entry.metadata() else { continue };
            if meta.is_dir() {
                if !is_link(&meta) && !is_cloud(&meta) {
                    waiting.push((entry.path(), relative));
                }
                continue;
            }
            if let Some(changed_at) = change(&name, &meta, now) {
                files.push(RecentFile { path: relative, changed_at });
            }
        }
    }
    work(path, false, files, now, FolderSize::measure(path).total())
}

fn loose(place: &Path, children: &[PathBuf], now: i64) -> Option<FolderWork> {
    let files: Vec<RecentFile> = children.iter().filter_map(|child| {
        let meta = std::fs::symlink_metadata(child).ok()?;
        if meta.is_dir() || is_link(&meta) {
            return None;
        }
        let name = child.file_name()?.to_string_lossy().into_owned();
        change(&name, &meta, now).map(|changed_at| RecentFile { path: name, changed_at })
    }).collect();
    let bytes = loose_files(place).iter().map(|file| FolderSize::measure(file).total()).sum();
    work(place, true, files, now, bytes)
}

fn work(path: &Path, is_loose: bool, mut files: Vec<RecentFile>, now: i64, bytes: i64) -> Option<FolderWork> {
    files.sort_by_key(|file| Reverse(file.changed_at));
    let latest = files.first()?.clone();
    files.retain(|file| now - file.changed_at < RECENT);
    Some(FolderWork { path: path.to_path_buf(), is_loose, files, latest, bytes })
}

/// Nil for folders, links, hidden and office lock files, and files dated in the future.
fn change(name: &str, meta: &std::fs::Metadata, now: i64) -> Option<i64> {
    if is_link(meta) {
        return None;
    }
    let ignored = name.starts_with("~$") || name == "desktop.ini" || name == "Thumbs.db";
    if ignored {
        return None;
    }
    let changed_at = meta.modified().ok()?.duration_since(UNIX_EPOCH).ok()?.as_secs() as i64;
    (changed_at <= now).then_some(changed_at)
}

fn is_in_cloud(path: &Path) -> bool {
    std::fs::symlink_metadata(path).is_ok_and(|meta| is_cloud(&meta))
}

fn is_plain_folder(path: &Path) -> bool {
    let Ok(meta) = std::fs::symlink_metadata(path) else { return false };
    meta.is_dir() && !is_link(&meta)
}

pub(crate) fn children(folder: &Path) -> Vec<PathBuf> {
    let Ok(entries) = std::fs::read_dir(folder) else { return vec![] };
    let mut names: Vec<PathBuf> = entries.flatten().filter(|entry| !entry.metadata().is_ok_and(|meta| is_hidden(&meta))).map(|entry| entry.path())
        .filter(|path| !path.file_name().is_some_and(|name| name.to_string_lossy().starts_with('.')))
        .collect();
    names.sort();
    names
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::fs::File;
    use std::sync::atomic::{AtomicU32, Ordering};
    use std::time::{Duration, SystemTime};

    struct Sandbox(PathBuf);

    impl Sandbox {
        fn new() -> Sandbox {
            static NEXT: AtomicU32 = AtomicU32::new(0);
            let root = std::env::temp_dir().join(format!("prune-folders-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
            std::fs::create_dir_all(&root).unwrap();
            Sandbox(root)
        }

        fn path(&self, name: &str) -> PathBuf { self.0.join(name) }

        fn write(&self, path: &str, text: &str) {
            let path = self.0.join(path);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, text).unwrap();
        }
    }

    impl Drop for Sandbox {
        fn drop(&mut self) { let _ = std::fs::remove_dir_all(&self.0); }
    }

    fn age(path: &Path, days: u64) {
        let when = SystemTime::now() - Duration::from_secs(days * 86_400);
        File::options().write(true).open(path).unwrap().set_modified(when).unwrap();
    }

    fn now() -> i64 { SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_secs() as i64 }

    #[cfg(unix)]
    fn link(from: &Path, to: &Path) { std::os::unix::fs::symlink(to, from).unwrap() }

    #[cfg(windows)]
    fn link(from: &Path, to: &Path) {
        use std::process::Command;
        // mklink takes a '/' in a path for one of its options.
        let [from, to] = [from, to].map(|path| path.to_string_lossy().replace('/', "\\"));
        let made = Command::new("cmd").args(["/C", "mklink", "/J"]).arg(from).arg(to).output().unwrap();
        assert!(made.status.success());
    }

    #[test]
    fn finds_folders_worked_on_without_git() {
        let box_ = Sandbox::new();
        box_.write("Documents/Thesis/chapters/one.docx", "x");
        age(&box_.path("Documents/Thesis/chapters/one.docx"), 3);
        // Windows keeps tiny files in its list of files, where they take no space of their own.
        let page = "x".repeat(5000);
        box_.write("Documents/Thesis/notes.txt", &page);
        age(&box_.path("Documents/Thesis/notes.txt"), 1);
        // Office leaves these next to an open document, and Windows keeps its own there.
        box_.write("Documents/Thesis/~$one.docx", "x");
        box_.write("Documents/Thesis/desktop.ini", "x");
        box_.write("Documents/Thesis/Thumbs.db", "x");
        box_.write("Documents/Thesis/.hidden", "x");
        box_.write("Documents/Thesis/old.txt", "x");
        age(&box_.path("Documents/Thesis/old.txt"), 90);
        // Old, only hidden or dependency files, or git: none of these are listed.
        box_.write("Documents/Taxes/2020.pdf", "x");
        age(&box_.path("Documents/Taxes/2020.pdf"), 400);
        box_.write("Documents/Site/node_modules/a.js", "x");
        box_.write("Documents/Code/app/main.swift", "x");
        // Loose files count on the Desktop, but not in Downloads.
        box_.write("Desktop/todo.txt", &page);
        age(&box_.path("Desktop/todo.txt"), 2);
        box_.write("Downloads/setup.zip", "x");
        link(&box_.path("Desktop/link"), &box_.path("Documents/Taxes"));

        let places = [("Desktop", true), ("Documents", true), ("Downloads", false)].map(|(name, counts_loose)| Place { path: box_.path(name), counts_loose });
        let found = recent(&places, &[box_.path("Documents/Code/app")], now());

        let names: Vec<String> = found.iter().map(|work| work.path.file_name().unwrap().to_string_lossy().into_owned()).collect();
        assert_eq!(names, ["Thesis", "Desktop"]);
        let paths: Vec<&str> = found[0].files.iter().map(|file| file.path.as_str()).collect();
        assert_eq!(paths, ["notes.txt", "chapters/one.docx"]);
        let loose: Vec<bool> = found.iter().map(|work| work.is_loose).collect();
        assert_eq!(loose, [false, true]);
        assert!(found.iter().all(|work| work.bytes > 0));
    }

    #[test]
    fn tells_git_and_plain_folders_apart_in_a_chosen_folder() {
        let box_ = Sandbox::new();
        let page = "x".repeat(5000);
        box_.write("Clients/Shop/.git/HEAD", "x");
        box_.write("Clients/Shop/readme.txt", &page);
        // A worktree next to the project is a task, so it is not a plain folder here.
        box_.write("Clients/Shop-fix/.git", "gitdir: somewhere");
        box_.write("Clients/Proposal/draft.docx", &page);
        box_.write("Clients/Old photos/one.jpg", &page);
        age(&box_.path("Clients/Old photos/one.jpg"), 120);
        box_.write("Clients/notes.txt", &page);
        box_.write("Clients/Windows/System32/a.dll", &page);
        box_.write("Clients/Users/dina/AppData/b.txt", &page);
        std::fs::create_dir_all(box_.path("Clients/Empty")).unwrap();
        let repos = [box_.path("Clients/Shop"), box_.path("Elsewhere/app")];
        let off_limits = [box_.path("Clients/Windows"), box_.path("Clients/Users/dina/AppData")];

        let found = chosen(&box_.path("Clients"), &repos, &off_limits, now());
        assert!(found.is_reachable);
        assert_eq!(found.repos, [box_.path("Clients/Shop")]);
        let mut names: Vec<String> = found.folders.iter().map(|work| work.path.file_name().unwrap().to_string_lossy().into_owned()).collect();
        // Untouched for long, and still listed because the user asked for this folder.
        let old = found.folders.last().unwrap();
        assert!(names.last().unwrap() == "Old photos" && old.files.is_empty() && old.latest.path == "one.jpg");
        names.sort();
        assert_eq!(names, ["Clients", "Old photos", "Proposal"]);

        let project = chosen(&box_.path("Clients/Shop"), &repos, &off_limits, now());
        assert!(project.repos.len() == 1 && project.folders.is_empty());
        assert!(chosen(&box_.path("Clients/Windows"), &[], &off_limits, now()).folders.is_empty());
        assert!(!chosen(&box_.path("Missing"), &[], &off_limits, now()).is_reachable);
    }

    #[test]
    fn a_folder_holding_a_repo_is_left_to_the_tasks() {
        let box_ = Sandbox::new();
        box_.write("Documents/Code/app/main.swift", "x");
        box_.write("Documents/Code/notes.txt", "x");
        let places = [Place { path: box_.path("Documents"), counts_loose: true }];
        assert!(recent(&places, &[box_.path("Documents/Code/app")], now()).is_empty());
    }
}
