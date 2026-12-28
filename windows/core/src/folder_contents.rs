//! What lies in a folder, put in groups with a reason. Only reads. The Mac has the same in `FolderContentsScanner`.

use crate::folder_size::FolderSize;
use crate::folders;
use crate::paths::{self, is_cloud, is_link};
use serde::Serialize;
use std::cmp::Reverse;
use std::collections::{HashMap, HashSet};
use std::fs::Metadata;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Kind { Folder, Installer, Video, Picture, Document, Archive, Other }

/// Why entries are shown together. Each one is only in the first group that fits, so no size counts twice.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Group {
    Installer,
    /// The same file again. The other one stays.
    Twin,
    /// An archive next to a folder of the same name.
    Unpacked,
    Screenshot,
    Untouched,
    Rest,
}

/// Why it cannot be picked. It is still listed.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Blocker {
    /// It holds a git project, or lies in one.
    Project,
    /// It belongs to Windows, or is a folder every PC has.
    System,
    /// It, or something in it, is only in the cloud. It takes no space here, and deleting it would delete it everywhere.
    Cloud,
    /// Part of it cannot be read, so nobody can tell what would go along.
    Unreadable,
}

/// One file or folder lying directly in a folder the user opened.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FolderEntry {
    pub path: PathBuf,
    pub kind: Kind,
    pub group: Group,
    pub bytes: i64,
    /// The last time it was made here or changed; of a folder, also anything inside. Windows does not reliably tell when a file was opened.
    pub touched_at: i64,
    /// Files inside a folder. None for a file.
    pub file_count: Option<usize>,
    /// The one that stays, for a `Twin`.
    pub twin: Option<PathBuf>,
    pub blocker: Option<Blocker>,
    /// To notice any change later: the newest change to the smallest step, and all lengths together.
    #[serde(skip)]
    stamp: (Option<SystemTime>, u64),
}

impl FolderEntry {
    fn is_same(&self, other: &FolderEntry) -> bool {
        self.kind == other.kind && self.bytes == other.bytes && self.file_count == other.file_count && self.stamp == other.stamp
    }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FolderContents {
    pub path: PathBuf,
    /// False when it is gone, its disk is not connected, or Windows does not let Prune look.
    pub is_readable: bool,
    /// Biggest first.
    pub entries: Vec<FolderEntry>,
}

/// What must never be offered.
#[derive(Clone, Debug, Default)]
pub struct Guard {
    pub home: PathBuf,
    /// Folders every user has, such as Documents. What is in them may go, they themselves may not.
    pub own_places: Vec<PathBuf>,
    /// Nothing in these may go.
    pub off_limits: Vec<PathBuf>,
}

impl Guard {
    pub fn of_this_user() -> Option<Guard> {
        let home = std::env::home_dir()?;
        let mut own_places: Vec<PathBuf> = folders::places().into_iter().map(|place| place.path).collect();
        own_places.extend(["Desktop", "Documents", "Downloads", "Pictures", "Music", "Videos", "Contacts", "Favorites", "Links", "Saved Games", "Searches", "3D Objects"].map(|name| home.join(name)));
        own_places.extend(["OneDrive", "OneDriveConsumer", "OneDriveCommercial"].iter().filter_map(std::env::var_os).map(PathBuf::from));
        #[cfg(not(windows))]
        own_places.extend([("XDG_PICTURES_DIR", "Pictures"), ("XDG_MUSIC_DIR", "Music"), ("XDG_VIDEOS_DIR", "Videos"), ("XDG_TEMPLATES_DIR", "Templates"), ("XDG_PUBLICSHARE_DIR", "Public")].map(|(name, usual)| crate::desktop::own_folder(name, usual, &home)));
        let mut off_limits = folders::off_limits();
        if let Some(drive) = std::env::var_os("SystemDrive") {
            let root = PathBuf::from(format!("{}\\", drive.to_string_lossy()));
            off_limits.extend(["Windows", "Program Files", "Program Files (x86)", "ProgramData", "PerfLogs", "Recovery", "Boot", "EFI", "$Recycle.Bin", "System Volume Information"].map(|name| root.join(name)));
        }
        Some(Guard { home, own_places, off_limits })
    }

    /// With every path as Windows itself names it, so that a short name or a link does not slip through.
    fn real(&self) -> Guard {
        let real = |paths: &[PathBuf]| paths.iter().map(|path| paths::real(path)).collect();
        Guard { home: paths::real(&self.home), own_places: real(&self.own_places), off_limits: real(&self.off_limits) }
    }

    /// Set when nothing in the folder may be picked one by one.
    fn around(&self, folder: &Path) -> Option<Blocker> {
        // Next to the user's own folder lie those of others.
        let is_users = self.home.parent().is_some_and(|users| paths::key(users) == paths::key(folder));
        if is_users || self.off_limits.iter().any(|place| paths::is_inside(folder, place)) { return Some(Blocker::System) }
        folder.ancestors().any(|place| std::fs::symlink_metadata(place.join(".git")).is_ok()).then_some(Blocker::Project)
    }

    /// The folder itself, or one it holds, is one that has to stay.
    fn protects(&self, path: &Path) -> bool {
        // On Linux an app's settings and the user's keys lie in the home folder, such as ".ssh". The dot hides them from people.
        let is_dotted = path.file_name().is_some_and(|name| name.to_string_lossy().starts_with('.'));
        if !cfg!(windows) && is_dotted && path.parent().is_some_and(|parent| paths::key(parent) == paths::key(&self.home)) { return true }
        self.off_limits.iter().any(|place| paths::is_inside(path, place)) || self.off_limits.iter().chain(&self.own_places).chain([&self.home]).any(|place| paths::is_inside(place, path))
    }
}

const SCREENSHOT_AGE: i64 = 30 * 86_400;
const UNTOUCHED_AGE: i64 = 180 * 86_400;

pub fn scan(folder: &Path, guard: &Guard, now: i64) -> FolderContents {
    let is_plain = std::fs::symlink_metadata(folder).is_ok_and(|meta| meta.is_dir() && !is_link(&meta) && !is_cloud(&meta));
    if !is_plain || std::fs::read_dir(folder).is_err() { return FolderContents { path: folder.into(), is_readable: false, entries: vec![] } }
    let guard = guard.real();
    let around = guard.around(&paths::real(folder));
    let children = folders::children(folder);
    // Side by side, because one huge folder would hold up the rest.
    let next = std::sync::atomic::AtomicUsize::new(0);
    let mut entries: Vec<FolderEntry> = std::thread::scope(|scope| {
        let workers: Vec<_> = (0..4).map(|_| scope.spawn(|| {
            let mut own = vec![];
            while let Some(child) = children.get(next.fetch_add(1, std::sync::atomic::Ordering::Relaxed)) { own.extend(entry(child, around, &guard)) }
            own
        })).collect();
        workers.into_iter().flat_map(|worker| worker.join().unwrap_or_default()).collect()
    });
    entries.sort_by(|a, b| Reverse(a.bytes).cmp(&Reverse(b.bytes)).then_with(|| a.path.cmp(&b.path)));
    group(&mut entries, now);
    FolderContents { path: folder.into(), is_readable: true, entries }
}

/// The same entry as it is now. Its group is not looked up again. None when it is gone or nothing Prune lists.
pub fn again(old: &FolderEntry, guard: &Guard) -> Option<FolderEntry> {
    let guard = guard.real();
    entry(&old.path, guard.around(&paths::real(old.path.parent()?)), &guard)
}

/// True while it can still go the way the user saw it.
pub fn is_unchanged(old: &FolderEntry, now: &FolderEntry) -> bool { old.is_same(now) }

fn name_of(path: &Path) -> String { path.file_name().unwrap_or_default().to_string_lossy().into_owned() }

fn seconds(time: Option<SystemTime>) -> i64 { time.and_then(|time| time.duration_since(UNIX_EPOCH).ok()).map_or(0, |passed| passed.as_secs() as i64) }

fn entry(path: &Path, around: Option<Blocker>, guard: &Guard) -> Option<FolderEntry> {
    let meta = std::fs::symlink_metadata(path).ok()?;
    let name = name_of(path);
    // Office leaves "~$" files next to an open document.
    if is_link(&meta) || name.starts_with("~$") || ["desktop.ini", "thumbs.db"].contains(&name.to_lowercase().as_str()) { return None }
    // Made counts too: a downloaded file often carries the date it was changed on someone else's computer.
    let made = seconds(meta.created().ok());
    let mut found = FolderEntry {
        path: path.into(), kind: if meta.is_dir() { Kind::Folder } else { kind(&name) }, group: Group::Rest, bytes: FolderSize::measure(path).total(),
        touched_at: made.max(seconds(meta.modified().ok())), file_count: None, twin: None,
        blocker: around.or_else(|| guard.protects(&paths::real(path)).then_some(Blocker::System)), stamp: (meta.modified().ok(), meta.len()),
    };
    if is_cloud(&meta) { found.blocker = found.blocker.or(Some(Blocker::Cloud)) }
    else if meta.is_dir() {
        let inside = inside(path);
        found.file_count = Some(inside.files);
        found.touched_at = found.touched_at.max(seconds(inside.newest));
        found.stamp = (found.stamp.0.max(inside.newest), inside.length);
        found.blocker = found.blocker.or(inside.blocker);
    }
    Some(found)
}

#[derive(Default)]
struct Inside { files: usize, newest: Option<SystemTime>, length: u64, blocker: Option<Blocker> }

/// Hidden files count as well: they go along when the folder is deleted.
fn inside(folder: &Path) -> Inside {
    let mut found = Inside::default();
    let (mut is_unreadable, mut has_cloud, mut holds_project) = (false, false, false);
    let mut waiting = vec![folder.to_path_buf()];
    while let Some(folder) = waiting.pop() {
        let Ok(entries) = std::fs::read_dir(&folder) else { is_unreadable = true; continue };
        for entry in entries {
            let Ok(entry) = entry else { is_unreadable = true; continue };
            if entry.file_name().eq_ignore_ascii_case(".git") { holds_project = true }
            let Ok(meta) = entry.metadata() else { is_unreadable = true; continue };
            if is_cloud(&meta) { has_cloud = true; if meta.is_dir() { continue } }
            if meta.is_dir() && !is_link(&meta) { waiting.push(entry.path()); continue }
            found.files += 1;
            found.length += meta.len();
            found.newest = found.newest.max(meta.modified().ok());
        }
    }
    found.blocker = if holds_project { Some(Blocker::Project) } else if has_cloud { Some(Blocker::Cloud) } else { is_unreadable.then_some(Blocker::Unreadable) };
    found
}

fn kind(name: &str) -> Kind {
    let Some((_, ending)) = name.rsplit_once('.') else { return Kind::Other };
    match ending.to_lowercase().as_str() {
        "exe" | "msi" | "msix" | "msixbundle" | "appx" | "appxbundle" | "dmg" | "pkg" => Kind::Installer,
        "mp4" | "mov" | "m4v" | "mkv" | "avi" | "webm" | "wmv" | "mpg" | "mpeg" => Kind::Video,
        "png" | "jpg" | "jpeg" | "heic" | "heif" | "gif" | "webp" | "tiff" | "tif" | "bmp" | "svg" | "raw" | "dng" | "psd" | "avif" => Kind::Picture,
        "pdf" | "doc" | "docx" | "xls" | "xlsx" | "csv" | "ppt" | "pptx" | "txt" | "md" | "rtf" | "odt" | "ods" | "odp" | "epub" => Kind::Document,
        "zip" | "rar" | "7z" | "tar" | "gz" | "tgz" | "bz2" | "xz" | "zst" => Kind::Archive,
        _ => Kind::Other,
    }
}

fn group(entries: &mut [FolderEntry], now: i64) {
    let twins = twins(entries);
    let unpacked: HashSet<String> = entries.iter().filter(|entry| entry.kind == Kind::Folder && entry.bytes > 0).map(|entry| name_of(&entry.path).to_lowercase()).collect();
    for entry in entries.iter_mut().filter(|entry| entry.blocker.is_none()) {
        let age = now - entry.touched_at;
        let name = name_of(&entry.path).to_lowercase();
        entry.twin = twins.get(&entry.path).filter(|_| entry.kind != Kind::Installer).cloned();
        entry.group = if entry.kind == Kind::Installer { Group::Installer } else if entry.twin.is_some() { Group::Twin }
            else if entry.kind == Kind::Archive && unpacked.contains(stem(&name)) { Group::Unpacked }
            else if entry.kind == Kind::Picture && age > SCREENSHOT_AGE && is_screenshot(&name) { Group::Screenshot }
            else if age > UNTOUCHED_AGE { Group::Untouched } else { Group::Rest };
    }
}

/// "photos.tar.gz" was packed from "photos".
fn stem(name: &str) -> &str {
    let name = name.rsplit_once('.').map_or(name, |(stem, _)| stem);
    name.strip_suffix(".tar").unwrap_or(name)
}

fn is_screenshot(name: &str) -> bool { ["screenshot", "screen shot", "tangkapan layar", "cuplikan layar"].iter().any(|start| name.starts_with(start)) }

/// Files that are the same byte for byte as one that stays, and which one that is.
fn twins(entries: &[FolderEntry]) -> HashMap<PathBuf, PathBuf> {
    let mut by_length: HashMap<u64, Vec<&FolderEntry>> = HashMap::new();
    for entry in entries.iter().filter(|entry| entry.kind != Kind::Folder && entry.kind != Kind::Installer && entry.blocker.is_none() && entry.stamp.1 > 0) {
        by_length.entry(entry.stamp.1).or_default().push(entry);
    }
    let mut found = HashMap::new();
    for mut same in by_length.into_values().filter(|same| same.len() > 1) {
        // "photo.jpg" stays and "photo (1).jpg" goes; with names as long, the older one stays.
        same.sort_by_key(|entry| (name_of(&entry.path).chars().count(), entry.touched_at, entry.path.clone()));
        let mut kept: Vec<&FolderEntry> = vec![];
        for entry in same {
            match kept.iter().find(|first| holds_the_same(&first.path, &entry.path)) {
                Some(first) => { found.insert(entry.path.clone(), first.path.clone()); }
                None => kept.push(entry),
            }
        }
    }
    found
}

/// Looked at again right before one of them is deleted.
pub fn are_twins(a: &Path, b: &Path) -> bool {
    let plain = |path: &Path| std::fs::symlink_metadata(path).ok().filter(|meta: &Metadata| meta.is_file() && !is_link(meta) && !is_cloud(meta)).map(|meta| meta.len());
    paths::key(&paths::real(a)) != paths::key(&paths::real(b)) && plain(a).is_some_and(|length| length > 0 && plain(b) == Some(length)) && holds_the_same(a, b)
}

fn holds_the_same(a: &Path, b: &Path) -> bool {
    let (Ok(mut a), Ok(mut b)) = (std::fs::File::open(a), std::fs::File::open(b)) else { return false };
    let (mut first, mut second) = (vec![0u8; 1 << 20], vec![0u8; 1 << 20]);
    loop {
        let (Some(read), Some(other)) = (fill(&mut a, &mut first), fill(&mut b, &mut second)) else { return false };
        if read != other || first[..read] != second[..other] { return false }
        if read == 0 { return true }
    }
}

/// One read may give less than there is.
fn fill(file: &mut std::fs::File, room: &mut [u8]) -> Option<usize> {
    let mut filled = 0;
    while filled < room.len() {
        match file.read(&mut room[filled..]) {
            Ok(0) => break,
            Ok(read) => filled += read,
            Err(error) if error.kind() == std::io::ErrorKind::Interrupted => {}
            Err(_) => return None,
        }
    }
    Some(filled)
}
