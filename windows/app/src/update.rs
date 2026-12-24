//! A newer Prune. The window only asks; which file is fetched and started is decided here.

use crate::browser;
use crate::git::background;
use prune_core::app_updater::{self, AppUpdate, Problem};
use std::path::PathBuf;
use std::sync::Mutex;
use tauri::{AppHandle, State};

/// What the last check found, and its installer once that is downloaded.
#[derive(Default)]
pub struct Found(Mutex<Option<(AppUpdate, Option<PathBuf>)>>);

impl Found {
    fn get(&self) -> Option<(AppUpdate, Option<PathBuf>)> { self.0.lock().ok().and_then(|found| found.clone()) }
    fn set(&self, found: Option<(AppUpdate, Option<PathBuf>)>) {
        if let Ok(mut held) = self.0.lock() { *held = found; }
    }
}

#[tauri::command]
pub fn app_version() -> &'static str { env!("CARGO_PKG_VERSION") }

/// The newer version, or None when this is the newest.
#[tauri::command]
pub async fn check_update(found: State<'_, Found>) -> Result<Option<String>, Problem> {
    let update = background(|| app_updater::check(env!("CARGO_PKG_VERSION"))).await.map_err(|_| Problem::NoAnswer)??;
    let version = update.as_ref().map(|update| update.version.clone());
    found.set(update.map(|update| (update, None)));
    Ok(version)
}

/// Called only after the question whether to update.
#[tauri::command]
pub async fn download_update(found: State<'_, Found>) -> Result<(), Problem> {
    let (update, _) = found.get().ok_or(Problem::NoAnswer)?;
    let wanted = update.clone();
    let file = background(move || app_updater::download(&wanted)).await.map_err(|_| Problem::NoAnswer)??;
    found.set(Some((update, Some(file))));
    Ok(())
}

/// Starts the downloaded installer and closes Prune, which the installer opens again.
#[tauri::command]
pub async fn start_update(app: AppHandle, found: State<'_, Found>) -> Result<(), Problem> {
    let Some((update, Some(file))) = found.get() else { return Err(Problem::NoAnswer) };
    background(move || app_updater::start(&file, &update)).await.map_err(|_| Problem::NotPermitted)??;
    app.exit(0);
    Ok(())
}

/// For when updating from inside the app fails.
#[tauri::command]
pub async fn open_release_page() -> Result<(), String> { background(|| browser::open(app_updater::RELEASE_PAGE)).await? }
