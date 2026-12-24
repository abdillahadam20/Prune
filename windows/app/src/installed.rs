//! The apps on this PC that can be uninstalled.

use crate::git::background;
use prune_core::disk_map::Places;
use prune_core::installed::{self, InstalledApp};
use prune_core::icons;
use prune_core::shell::command;
use prune_core::{processes, work};
use serde::Serialize;
use std::sync::Mutex;
use tauri::ipc::Response;
use tauri::State;

/// The last list. The window only names what to uninstall; what is started is decided from here.
#[derive(Default)]
pub struct Installed(Mutex<Vec<InstalledApp>>);

impl Installed {
    pub fn find(&self, id: &str) -> Option<InstalledApp> { self.0.lock().ok()?.iter().find(|app| app.id == id).cloned() }
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Row {
    #[serde(flatten)]
    app: InstalledApp,
    is_rare: bool,
}

/// Only reads. Without the list of open programs nothing is offered.
#[tauri::command]
pub async fn scan_installed(installed: State<'_, Installed>) -> Result<Vec<Row>, String> {
    let places = Places::of_this_user().ok_or("no home folder")?;
    let apps = background(move || processes::all().map(|open| installed::scan(&places, &open))).await?.ok_or("Windows does not tell which programs are open")?;
    *installed.0.lock().map_err(|error| error.to_string())? = apps.clone();
    let now = work::now();
    Ok(apps.into_iter().map(|app| Row { is_rare: app.is_rare(now), app }).collect())
}

/// The icon of an app on the last list, as `icons::read` gives it. Empty when it has none.
#[tauri::command]
pub async fn installed_icon(id: String, installed: State<'_, Installed>) -> Result<Response, String> {
    let source = installed.find(&id).and_then(|app| app.icon);
    background(move || Response::new(source.and_then(|source| icons::read(&source)).unwrap_or_default())).await
}

/// Windows' own list, for apps whose uninstaller Prune does not start.
#[tauri::command]
pub async fn open_app_settings() -> Result<(), String> {
    if !cfg!(windows) { return Err("only on Windows".into()) }
    command("explorer").arg("ms-settings:appsfeatures").spawn().map(|_| ()).map_err(|error| error.to_string())
}
