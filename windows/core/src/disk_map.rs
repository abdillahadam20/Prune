//! What fills the disk: the places Windows keeps files in, and what is directly inside one.
//! Only reads, never through a link or into a file that is only in the cloud.

use crate::folder_size::FolderSize;
use crate::paths::{is_cloud, is_link, key};
use serde::Serialize;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicUsize, Ordering};
use std::sync::Mutex;

/// Six at once: the disk answers one at a time, and more only queues.
const THREADS: usize = 6;

/// Developer tools keep downloads and versions of their own here.
const TOOLS: &[&str] = &[
    ".android", ".bun", ".cargo", ".cocoapods", ".conda", ".deno", ".docker", ".gem", ".gradle", ".local", ".m2", ".npm",
    ".nvm", ".pnpm-store", ".pub-cache", ".pyenv", ".rbenv", ".rustup", ".sdkman", ".vscode", ".yarn", ".claude", ".cursor",
];

/// Where Windows puts things on this PC. Tests point it at a folder they own.
#[derive(Clone, Debug)]
pub struct Places {
    pub home: PathBuf,
    pub local: PathBuf,
    pub roaming: PathBuf,
    pub program_files: PathBuf,
    pub program_files_x86: PathBuf,
    pub program_data: PathBuf,
    pub windows: PathBuf,
}

impl Places {
    pub fn of_this_user() -> Option<Places> {
        let home = std::env::home_dir()?;
        if cfg!(target_os = "linux") {
            // Everything of the user is in the home folder; the rest is apps, what they keep for everyone, and Linux itself.
            let opt = PathBuf::from("/opt");
            return Some(Places { local: home.join(".cache"), roaming: home.join(".config"), program_files: opt.clone(), program_files_x86: opt, program_data: "/var".into(), windows: "/usr".into(), home });
        }
        let from_env = |name: &str| std::env::var_os(name).map(PathBuf::from);
        let local = from_env("LOCALAPPDATA").unwrap_or_else(|| home.join("AppData").join("Local"));
        let roaming = from_env("APPDATA").unwrap_or_else(|| home.join("AppData").join("Roaming"));
        // The folder names stay English on every language of Windows; only Explorer translates them.
        // Without the slash, "C:" joined with a name would mean the folder Prune happens to be in.
        let drive = PathBuf::from(std::env::var("SystemDrive").unwrap_or_else(|_| "C:".into()) + "\\");
        Some(Places {
            local,
            roaming,
            program_files: from_env("ProgramFiles").unwrap_or_else(|| drive.join("Program Files")),
            program_files_x86: from_env("ProgramFiles(x86)").unwrap_or_else(|| drive.join("Program Files (x86)")),
            program_data: from_env("ProgramData").unwrap_or_else(|| drive.join("ProgramData")),
            windows: from_env("SystemRoot").unwrap_or_else(|| drive.join("Windows")),
            home,
        })
    }
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Kind {
    /// Downloads of a developer tool, removed from within that tool.
    Tool,
    /// Settings and data. Prune only shows it.
    Data,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Part {
    pub name: String,
    pub bytes: i64,
    /// False for files and links, which have nothing to open.
    pub is_folder: bool,
    /// False when Windows would not let it be read; its bytes are then unknown, not zero.
    pub is_readable: bool,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DiskFolder {
    pub path: PathBuf,
    pub kind: Kind,
    /// What is directly inside, biggest first.
    pub parts: Vec<Part>,
    /// False for a folder Windows protected, such as another user's profile.
    pub is_readable: bool,
}

impl DiskFolder {
    pub fn bytes(&self) -> i64 { self.parts.iter().map(|part| part.bytes).sum() }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Contents {
    pub parts: Vec<Part>,
    pub is_readable: bool,
}

/// The places Windows fills, each measured through its children so one huge folder cannot hold the rest.
pub fn scan(places: &Places) -> Vec<DiskFolder> { fill(roots(places), vec![]) }

/// Every folder on another disk, and the files that lie beside them together under the disk itself.
pub fn scan_drive(drive: &Path) -> Vec<DiskFolder> {
    let (own, loose): (Vec<PathBuf>, Vec<PathBuf>) = children(drive).unwrap_or_default().into_iter()
        .filter(|path| !OF_WINDOWS.contains(&file_name(path).to_lowercase().as_str())).partition(|path| path.is_dir());
    let files: Vec<(usize, PathBuf)> = loose.into_iter().map(|path| (0, path)).collect();
    let parts = measure(&files).into_iter().map(|(_, part)| part).filter(|part| part.bytes > 0).collect();
    let beside = DiskFolder { path: drive.to_path_buf(), kind: Kind::Data, parts, is_readable: true };
    let kind = |path: &Path| if TOOLS.contains(&file_name(path).to_lowercase().as_str()) { Kind::Tool } else { Kind::Data };
    fill(own.into_iter().map(|path| { let kind = kind(&path); (path, kind) }).collect(), vec![beside])
}

/// On every disk, closed to the user and not theirs to clean here.
const OF_WINDOWS: &[&str] = &["system volume information", "$recycle.bin", "lost+found"];

fn file_name(path: &Path) -> String { path.file_name().map(|name| name.to_string_lossy().into_owned()).unwrap_or_default() }

fn fill(roots: Vec<(PathBuf, Kind)>, mut folders: Vec<DiskFolder>) -> Vec<DiskFolder> {
    let mut jobs: Vec<(usize, PathBuf)> = vec![];
    for (path, kind) in roots {
        let Some(children) = children(&path) else {
            folders.push(DiskFolder { path, kind, parts: vec![], is_readable: false });
            continue;
        };
        let index = folders.len();
        folders.push(DiskFolder { path, kind, parts: vec![], is_readable: true });
        jobs.extend(children.into_iter().map(|child| (index, child)));
    }
    for (index, part) in measure(&jobs) {
        if part.bytes > 0 || !part.is_readable { folders[index].parts.push(part) }
    }
    for folder in &mut folders { folder.parts.sort_by(biggest_first) }
    folders.retain(|folder| !folder.is_readable || folder.bytes() > 0);
    folders.sort_by(|a, b| b.bytes().cmp(&a.bytes()).then_with(|| key(&a.path).cmp(&key(&b.path))));
    folders
}

/// The same listing for any folder shown on the map.
pub fn contents(folder: &Path) -> Contents {
    let Some(meta) = plain(folder) else { return Contents { parts: vec![], is_readable: false } };
    if !meta.is_dir() {
        return Contents { parts: vec![], is_readable: false };
    }
    let Some(children) = children(folder) else { return Contents { parts: vec![], is_readable: false } };
    let jobs: Vec<(usize, PathBuf)> = children.into_iter().enumerate().collect();
    let mut parts: Vec<Part> = measure(&jobs).into_iter().map(|(_, part)| part)
        .filter(|part| part.bytes > 0 || !part.is_readable).collect();
    parts.sort_by(biggest_first);
    Contents { parts, is_readable: true }
}

/// The user's own folders first, then the folders of every app and of Windows itself.
/// Other drives are left out: the Mac shows the disk it starts from and no other either.
fn roots(places: &Places) -> Vec<(PathBuf, Kind)> {
    let mut roots = vec![];
    for folder in children(&places.home).unwrap_or_default() {
        let Some(meta) = plain(&folder) else { continue };
        if meta.is_dir() && !own_name(&folder) { add(&mut roots, folder.clone(), kind(&folder)) }
    }
    for folder in [&places.local, &places.roaming, &places.program_files, &places.program_files_x86,
                   &places.program_data, &places.windows] {
        if plain(folder).is_some_and(|meta| meta.is_dir()) { add(&mut roots, folder.clone(), Kind::Data) }
    }
    roots
}

/// A place is listed once, even when a test or a moved profile puts it inside the home folder.
fn add(roots: &mut Vec<(PathBuf, Kind)>, path: PathBuf, kind: Kind) {
    if !roots.iter().any(|(known, _)| key(known) == key(&path)) { roots.push((path, kind)) }
}

/// AppData is counted as Local and Roaming, so its own row would show the same bytes twice.
fn own_name(folder: &Path) -> bool {
    folder.file_name().is_some_and(|name| name.eq_ignore_ascii_case("appdata"))
}

fn kind(folder: &Path) -> Kind {
    let name = folder.file_name().map_or_else(String::new, |name| name.to_string_lossy().to_lowercase());
    // On Linux .local is where every app keeps its data, not a tool.
    if TOOLS.contains(&name.as_str()) && (cfg!(windows) || name != ".local") { Kind::Tool } else { Kind::Data }
}

pub(crate) fn biggest_first(a: &Part, b: &Part) -> std::cmp::Ordering {
    b.bytes.cmp(&a.bytes).then_with(|| a.name.cmp(&b.name))
}

/// A folder or file that Prune may look at: never a link, never something that is only in the cloud.
fn plain(path: &Path) -> Option<std::fs::Metadata> {
    let meta = std::fs::symlink_metadata(path).ok()?;
    if is_link(&meta) || is_cloud(&meta) { return None }
    Some(meta)
}

/// Everything directly inside, links and cloud files left out. None when it cannot be read.
fn children(folder: &Path) -> Option<Vec<PathBuf>> {
    let entries = std::fs::read_dir(folder).ok()?;
    Some(entries.flatten().filter(|entry| plain(&entry.path()).is_some()).map(|entry| entry.path()).collect())
}

/// Every job on its own thread from a fixed pool, so an unreadable or slow folder holds no other.
fn measure(jobs: &[(usize, PathBuf)]) -> Vec<(usize, Part)> {
    let threads = jobs.len().min(THREADS).min(std::thread::available_parallelism().map_or(1, |count| count.get()));
    if threads == 0 { return vec![] }
    let next = AtomicUsize::new(0);
    let found: Mutex<Vec<(usize, Part)>> = Mutex::new(Vec::with_capacity(jobs.len()));
    std::thread::scope(|scope| {
        for _ in 0..threads {
            scope.spawn(|| loop {
                let index = next.fetch_add(1, Ordering::Relaxed);
                let Some((folder, path)) = jobs.get(index) else { break };
                let part = one(path);
                if let Ok(mut found) = found.lock() { found.push((*folder, part)) }
            });
        }
    });
    found.into_inner().unwrap_or_default()
}

fn one(path: &Path) -> Part {
    let meta = plain(path);
    let is_folder = meta.as_ref().is_some_and(std::fs::Metadata::is_dir);
    let is_readable = match &meta {
        Some(meta) if is_folder => std::fs::read_dir(path).is_ok(),
        Some(_) => true,
        None => false,
    };
    Part {
        name: path.file_name().map_or_else(|| path.to_string_lossy().into_owned(), |name| name.to_string_lossy().into_owned()),
        bytes: FolderSize::measure(path).total(),
        is_folder,
        is_readable,
    }
}
