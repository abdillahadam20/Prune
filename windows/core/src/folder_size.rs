use crate::paths::{is_cloud, is_link};
use std::collections::HashMap;
use std::fs::Metadata;
use std::path::Path;

/// The disk and the file's number on it.
type FileId = (u64, u64);

#[derive(Clone, Copy, Debug)]
struct Linked { bytes: i64, links: u64, seen: u64 }

/// Disk space a folder takes, reading only what the file system knows about each file.
#[derive(Clone, Debug, Default)]
pub struct FolderSize { plain: i64, linked: HashMap<FileId, Linked> }

impl FolderSize {
    /// Every file counted once, however many hard links point at it.
    pub fn total(&self) -> i64 { self.plain + self.linked.values().map(|file| file.bytes).sum::<i64>() }

    /// What deleting the folder frees at most: a file also linked from elsewhere stays on disk.
    pub fn freeable(&self) -> i64 {
        self.plain + self.linked.values().filter(|file| file.seen >= file.links).map(|file| file.bytes).sum::<i64>()
    }

    pub fn add(&mut self, other: FolderSize) {
        self.plain += other.plain;
        for (id, file) in other.linked {
            self.linked.entry(id).and_modify(|known| known.seen += file.seen).or_insert(file);
        }
    }

    /// Never goes through a link. Folders that cannot be read count as empty.
    pub fn measure(path: &Path) -> FolderSize {
        let mut size = FolderSize::default();
        let Ok(meta) = std::fs::symlink_metadata(path) else { return size };
        if is_link(&meta) || is_cloud(&meta) { return size }
        if !meta.is_dir() {
            size.count(path, &meta);
            return size;
        }
        let disk = disk(&meta);
        let mut waiting = vec![path.to_path_buf()];
        while let Some(folder) = waiting.pop() {
            let Ok(entries) = std::fs::read_dir(&folder) else { continue };
            for entry in entries.flatten() {
                // Comes with the listing on Windows, so nothing is opened.
                let Ok(meta) = entry.metadata() else { continue };
                // Listing a folder kept in the cloud would ask the cloud for it.
                if is_link(&meta) || is_cloud(&meta) { continue }
                // Another disk or a network folder that is mounted in here takes no room on this one.
                if meta.is_dir() { if self::disk(&meta) == disk { waiting.push(entry.path()) } } else { size.count(&entry.path(), &meta) }
            }
        }
        size
    }

    fn count(&mut self, path: &Path, meta: &Metadata) {
        if is_cloud(meta) { return }
        let bytes = bytes_on_disk(meta);
        match links(path, meta) {
            Some((id, links)) if links > 1 => self.linked.entry(id).or_insert(Linked { bytes, links, seen: 0 }).seen += 1,
            _ => self.plain += bytes,
        }
    }
}

#[cfg(unix)]
fn disk(meta: &Metadata) -> u64 { std::os::unix::fs::MetadataExt::dev(meta) }
/// Windows mounts through a junction, which is a link and never followed.
#[cfg(not(unix))]
fn disk(_: &Metadata) -> u64 { 0 }

#[cfg(unix)]
fn bytes_on_disk(meta: &Metadata) -> i64 {
    use std::os::unix::fs::MetadataExt;
    meta.blocks() as i64 * 512
}

/// Windows gives out space in blocks of 4 KB, except for tiny files, which fit in the list of files itself.
#[cfg(not(unix))]
fn bytes_on_disk(meta: &Metadata) -> i64 {
    let bytes = meta.len() as i64;
    if bytes < 700 { 0 } else { (bytes + 4095) / 4096 * 4096 }
}

#[cfg(unix)]
fn links(_: &Path, meta: &Metadata) -> Option<(FileId, u64)> {
    use std::os::unix::fs::MetadataExt;
    Some(((meta.dev(), meta.ino()), meta.nlink()))
}

/// Asking means opening the file, so only where hard links are common: pnpm's store and what it fills.
#[cfg(windows)]
fn links(path: &Path, _: &Metadata) -> Option<(FileId, u64)> {
    use std::os::windows::{fs::OpenOptionsExt, io::AsRawHandle};
    use windows::Win32::Foundation::HANDLE;
    use windows::Win32::Storage::FileSystem::{GetFileInformationByHandle, BY_HANDLE_FILE_INFORMATION, FILE_FLAG_OPEN_REPARSE_POINT};

    let is_likely = path.components().any(|part| {
        let part = part.as_os_str().to_string_lossy().to_lowercase();
        part == "node_modules" || part == ".pnpm-store" || part == "pnpm"
    });
    if !is_likely { return None }
    // Access 0: about the file, not its contents.
    let file = std::fs::OpenOptions::new().access_mode(0).custom_flags(FILE_FLAG_OPEN_REPARSE_POINT.0).open(path).ok()?;
    let mut info = BY_HANDLE_FILE_INFORMATION::default();
    unsafe { GetFileInformationByHandle(HANDLE(file.as_raw_handle()), &mut info).ok()? };
    let number = (u64::from(info.nFileIndexHigh) << 32) | u64::from(info.nFileIndexLow);
    Some(((u64::from(info.dwVolumeSerialNumber), number), u64::from(info.nNumberOfLinks)))
}
