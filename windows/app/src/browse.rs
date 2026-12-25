//! Looking through folders. The window only names a path; what it may be is decided from what was read here before.

use crate::git::background;
use crate::tasks::{file_window, folder_window};
use crate::{Scan, Scanned};
use prune_core::folder_contents::{self, Blocker, FolderContents, FolderEntry, Guard, Kind};
use prune_core::{paths, thumbnails, work};
use serde::Deserialize;
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use tauri::ipc::Response;
use tauri::State;

/// Every entry of the folders that were read, as it was then.
#[derive(Default)]
pub struct Browsed(Mutex<HashMap<String, FolderEntry>>);

/// A ticked file or folder, with what the question showed about it.
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ChosenFile { path: PathBuf, bytes: i64, touched_at: i64 }

impl Browsed {
    fn find(&self, path: &Path) -> Option<FolderEntry> { self.0.lock().ok()?.get(&paths::key(path)).cloned() }

    /// What the window showed must be what was read last. Copies go before the file they are a copy of.
    pub fn chosen(&self, files: &[ChosenFile]) -> Vec<FolderEntry> {
        let mut found: Vec<_> = files.iter().filter_map(|file| self.find(&file.path).filter(|entry| entry.bytes == file.bytes && entry.touched_at == file.touched_at)).collect();
        found.sort_by_key(|entry| entry.twin.is_none());
        found
    }

    fn take(&self, contents: &FolderContents) {
        let Ok(mut known) = self.0.lock() else { return };
        let folder = paths::key(&contents.path);
        known.retain(|_, entry| entry.path.parent().is_none_or(|parent| paths::key(parent) != folder));
        known.extend(contents.entries.iter().map(|entry| (paths::key(&entry.path), entry.clone())));
    }

    /// A place, a folder of the last scan, or one that was listed in a folder read before.
    fn may_read(&self, scan: &Scan, path: &Path) -> bool {
        let key = paths::key(path);
        scan.places.iter().chain(scan.folders.iter().map(|folder| &folder.path)).any(|known| paths::key(known) == key)
            || self.find(path).is_some_and(|entry| entry.kind == Kind::Folder)
    }
}

/// Only reads.
#[tauri::command]
pub async fn read_folder(path: PathBuf, scanned: State<'_, Scanned>, browsed: State<'_, Browsed>) -> Result<FolderContents, String> {
    if !browsed.may_read(&*scanned.read()?, &path) { return Err("that folder was not listed".into()) }
    let guard = Guard::of_this_user().ok_or("no home folder")?;
    let contents = background(move || folder_contents::scan(&path, &guard, work::now())).await?;
    browsed.take(&contents);
    Ok(contents)
}

/// Opens File Explorer at a file or folder, and never starts the file. `inside` opens the folder itself.
#[tauri::command]
pub async fn show_entry(path: PathBuf, inside: bool, scanned: State<'_, Scanned>, browsed: State<'_, Browsed>) -> Result<(), String> {
    let is_known = if inside { browsed.may_read(&*scanned.read()?, &path) } else { browsed.find(&path).is_some() };
    if !is_known { return Err("that was not listed".into()) }
    background(move || {
        // A file would be started.
        if inside && !path.is_dir() { return Err("that folder is gone".into()) }
        if inside { folder_window(&path) } else { file_window(&path) }.spawn().map(|_| ()).map_err(|error| error.to_string())
    }).await?
}

/// Empty when there is no picture. Files kept in the cloud would be downloaded for it, so those have none.
#[tauri::command]
pub async fn read_thumbnail(path: PathBuf, is_large: bool, browsed: State<'_, Browsed>) -> Result<Response, String> {
    let entry = browsed.find(&path).filter(|entry| matches!(entry.kind, Kind::Picture | Kind::Video | Kind::Document) && entry.blocker != Some(Blocker::Cloud));
    background(move || Response::new(entry
        .filter(|entry| std::fs::symlink_metadata(&entry.path).is_ok_and(|meta| meta.is_file() && !paths::is_cloud(&meta) && !paths::is_link(&meta)))
        .and_then(|entry| thumbnails::read(&entry.path, if is_large { 512 } else { 256 }))
        .map(|picture| picture.bytes()).unwrap_or_default())).await
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_and_deletes_only_what_was_listed() {
        let root = std::env::temp_dir().join(format!("prune-browse-{}", std::process::id()));
        std::fs::create_dir_all(root.join("Trip")).unwrap();
        for name in ["a.txt", "a (1).txt", "Trip/b.txt"] { std::fs::write(root.join(name), "text").unwrap() }
        let (browsed, scan) = (Browsed::default(), Scan { places: vec![root.clone()], ..Scan::default() });
        assert!(browsed.may_read(&scan, &root) && !browsed.may_read(&scan, &root.join("Trip")));
        let contents = folder_contents::scan(&root, &Guard::default(), work::now());
        browsed.take(&contents);
        assert!(browsed.may_read(&scan, &root.join("Trip")) && !browsed.may_read(&scan, &root.join("a.txt")));
        assert!(!browsed.may_read(&scan, &root.join("Trip/..")) && !browsed.may_read(&scan, root.parent().unwrap()));

        let ask = |name: &str, more: i64| {
            let entry = contents.entries.iter().find(|entry| entry.path.ends_with(name)).unwrap();
            ChosenFile { path: entry.path.clone(), bytes: entry.bytes + more, touched_at: entry.touched_at }
        };
        let names = |files: &[ChosenFile]| browsed.chosen(files).into_iter().map(|entry| entry.path.file_name().unwrap().to_string_lossy().into_owned()).collect::<Vec<_>>();
        assert_eq!(names(&[ask("a.txt", 0), ask("a (1).txt", 0)]), ["a (1).txt", "a.txt"]);
        assert!(names(&[ask("a.txt", 1), ChosenFile { path: root.join("Trip/b.txt"), bytes: 4, touched_at: 0 }]).is_empty());
        std::fs::remove_file(root.join("a.txt")).unwrap();
        browsed.take(&folder_contents::scan(&root, &Guard::default(), work::now()));
        assert!(names(&[ask("a.txt", 0)]).is_empty());
        std::fs::remove_dir_all(&root).unwrap();
    }
}
