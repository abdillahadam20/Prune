//! The Trash of Linux, by the freedesktop.org rules that every file manager there follows, so a file can be put back from any of them.
//! Moves, never deletes and never copies. Call it only from the plan, after the user confirmed.

use crate::paths;
use std::io::Write;
use std::os::unix::fs::{DirBuilderExt, MetadataExt};
use std::path::{Path, PathBuf};

/// True when the file or folder is in the Trash. False leaves it where it was.
pub(crate) fn put(path: &Path) -> bool {
    let Some(home) = std::env::home_dir() else { return false };
    let data = std::env::var_os("XDG_DATA_HOME").map(PathBuf::from).filter(|folder| folder.is_absolute()).unwrap_or_else(|| home.join(".local/share"));
    // SAFETY: takes nothing and cannot fail.
    let user = unsafe { libc::getuid() };
    trash_for(path, &data, user).is_some_and(|(trash, root)| move_into(path, &trash, root.as_deref()))
}

/// The user's own Trash, or the one at the top of the disk the file is on, because moving to another disk would mean copying.
fn trash_for(path: &Path, data: &Path, user: u32) -> Option<(PathBuf, Option<PathBuf>)> {
    let device = |path: &Path| std::fs::symlink_metadata(path).ok().map(|meta| meta.dev());
    let here = device(path)?;
    // It may not exist yet, but some folder above it does.
    if data.ancestors().find_map(device)? == here { return Some((data.join("Trash"), None)) }
    let top = path.ancestors().skip(1).take_while(|folder| device(folder) == Some(here)).last()?;
    Some((top.join(format!(".Trash-{user}")), Some(top.to_path_buf())))
}

fn move_into(path: &Path, trash: &Path, root: Option<&Path>) -> bool {
    let (files, notes) = (trash.join("files"), trash.join("info"));
    let is_plain = |folder: &Path| std::fs::symlink_metadata(folder).is_ok_and(|meta| meta.is_dir());
    for folder in [trash, &files, &notes] {
        let _ = std::fs::DirBuilder::new().recursive(true).mode(0o700).create(folder);
        // A link here could lead the file anywhere.
        if !is_plain(folder) { return false }
    }
    let Some(name) = path.file_name().map(|name| name.to_string_lossy().into_owned()) else { return false };
    let origin = root.and_then(|root| path.strip_prefix(root).ok()).unwrap_or(path);
    let Some(date) = now() else { return false };
    for number in 1..1000 {
        let name = if number == 1 { name.clone() } else { format!("{name}.{number}") };
        let (note, target) = (notes.join(format!("{name}.trashinfo")), files.join(&name));
        // Making the note first claims the name, also against another program that trashes something now.
        let Ok(mut file) = std::fs::OpenOptions::new().write(true).create_new(true).open(&note) else { if note.exists() { continue } else { return false } };
        // A leftover without a note would be overwritten by a rename.
        let is_free = std::fs::symlink_metadata(&target).is_err();
        let is_written = is_free && write!(file, "[Trash Info]\nPath={}\nDeletionDate={date}\n", paths::encoded(origin)).is_ok();
        if is_written && std::fs::rename(path, &target).is_ok() { return true }
        let _ = std::fs::remove_file(&note);
        if is_free { return false }
    }
    false
}

/// "2026-12-28T17:24:06", in the time of this place.
fn now() -> Option<String> {
    // SAFETY: both pointers are to values that live through the call, and `parts` is read only after it was filled.
    let parts = unsafe {
        let seconds = libc::time(std::ptr::null_mut());
        let mut parts = std::mem::MaybeUninit::<libc::tm>::zeroed();
        if libc::localtime_r(&seconds, parts.as_mut_ptr()).is_null() { return None }
        parts.assume_init()
    };
    Some(format!("{:04}-{:02}-{:02}T{:02}:{:02}:{:02}", parts.tm_year + 1900, parts.tm_mon + 1, parts.tm_mday, parts.tm_hour, parts.tm_min, parts.tm_sec))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn moves_with_a_note_that_says_where_it_was() {
        let root = std::env::temp_dir().join(format!("prune-trash-{}", std::process::id()));
        let (work, trash) = (root.join("my work"), root.join("share/Trash"));
        std::fs::create_dir_all(work.join("Thesis")).unwrap();
        std::fs::write(work.join("Thesis/one.txt"), "x").unwrap();
        assert_eq!(trash_for(&work.join("Thesis"), &root.join("share"), 1000), Some((trash.clone(), None)));
        assert!(move_into(&work.join("Thesis"), &trash, None));
        assert!(!work.join("Thesis").exists() && trash.join("files/Thesis/one.txt").exists());
        let note = std::fs::read_to_string(trash.join("info/Thesis.trashinfo")).unwrap();
        assert!(note.starts_with("[Trash Info]\nPath=/") && note.contains("/my%20work/Thesis\nDeletionDate=20"), "{note}");

        // The same name again, and one that lies there without a note: neither is overwritten.
        std::fs::write(trash.join("files/Thesis.2"), "someone else's").unwrap();
        std::fs::write(work.join("Thesis"), "second").unwrap();
        assert!(move_into(&work.join("Thesis"), &trash, Some(&root)));
        assert_eq!(std::fs::read_to_string(trash.join("files/Thesis.2")).unwrap(), "someone else's");
        assert_eq!(std::fs::read_to_string(trash.join("files/Thesis.3")).unwrap(), "second");
        assert!(std::fs::read_to_string(trash.join("info/Thesis.3.trashinfo")).unwrap().contains("Path=my%20work/Thesis\n"));

        // A Trash that is a link leads who knows where.
        std::os::unix::fs::symlink(&work, root.join("linked")).unwrap();
        std::fs::write(work.join("keep.txt"), "x").unwrap();
        assert!(!move_into(&work.join("keep.txt"), &root.join("linked"), None));
        assert!(!move_into(&work.join("gone.txt"), &trash, None) && !trash.join("info/gone.txt.trashinfo").exists());
        assert!(work.join("keep.txt").exists());
        std::fs::remove_dir_all(&root).unwrap();
    }
}
