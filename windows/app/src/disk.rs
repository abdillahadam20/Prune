//! The disk map's two reads. A folder may be opened only when an earlier answer named it, and
//! nothing here writes.

use prune_core::disk_map::{self, Contents, DiskFolder, Places};
use prune_core::{paths, usage};
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use tauri::async_runtime::spawn_blocking;
use tauri::State;

/// What each disk's newest map named, by the disk; "" is the one with Windows.
/// Compared with `paths::key`, so case and slashes never matter.
#[derive(Default)]
pub struct Listed(Mutex<HashMap<String, HashSet<String>>>);

fn keys(folders: &[DiskFolder]) -> HashSet<String> {
    let mut keys = HashSet::new();
    for folder in folders {
        keys.insert(paths::key(&folder.path));
        for part in &folder.parts {
            if part.is_folder {
                keys.insert(paths::key(&folder.path.join(&part.name)));
            }
        }
    }
    keys
}

fn known(listed: &Listed, path: &Path) -> Result<(), String> {
    let listed = listed.0.lock().map_err(|error| error.to_string())?;
    if listed.values().any(|keys| keys.contains(&paths::key(path))) { Ok(()) } else { Err("that folder was not in the last disk map".into()) }
}

/// The disks of this PC, with how much is free.
#[tauri::command]
pub async fn read_drives() -> Result<Vec<usage::Drive>, String> {
    spawn_blocking(usage::drives).await.map_err(|error| error.to_string())
}

/// What fills the disk: the places Windows keeps files in, or every folder of another disk, and what is directly inside each.
#[tauri::command]
pub async fn read_disk_map(listed: State<'_, Listed>, drive: Option<PathBuf>) -> Result<Vec<DiskFolder>, String> {
    let places = Places::of_this_user().ok_or("no home folder")?;
    let of = drive.as_deref().map(paths::key).unwrap_or_default();
    let folders = spawn_blocking(move || match drive {
        None => Ok(disk_map::scan(&places)),
        Some(drive) => usage::drives().into_iter().find(|known| !known.is_system && paths::key(&known.path) == paths::key(&drive))
            .map(|known| disk_map::scan_drive(&known.path)).ok_or("that disk is not connected"),
    }).await.map_err(|error| error.to_string())??;
    listed.0.lock().map_err(|error| error.to_string())?.insert(of, keys(&folders));
    Ok(folders)
}

/// What is directly inside one folder of the map. Its own folders may be opened next.
#[tauri::command]
pub async fn read_disk_contents(listed: State<'_, Listed>, path: PathBuf) -> Result<Contents, String> {
    known(&listed, &path)?;
    let folder = path.clone();
    let found = spawn_blocking(move || disk_map::contents(&folder)).await.map_err(|error| error.to_string())?;
    let mut listed = listed.0.lock().map_err(|error| error.to_string())?;
    listed.entry("opened".into()).or_default().extend(found.parts.iter().filter(|part| part.is_folder).map(|part| paths::key(&path.join(&part.name))));
    Ok(found)
}
