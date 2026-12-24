//! Which apps are open, how long each was left alone, and the way to Windows' own start-up list.

use crate::git::background;
use prune_core::apps::{self, OpenApp};
use prune_core::icons;
use prune_core::shell::command;
use prune_core::work::now;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tauri::ipc::Response;
use tauri::State;

/// When each app was last in front. Windows keeps no such record, so it starts with Prune itself.
pub struct Activity {
    started: i64,
    last_used: Mutex<HashMap<u32, i64>>,
    /// The last list. The window only names what to close; what it may be is decided from here.
    open: Mutex<Vec<OpenApp>>,
}

/// Names one run of an app.
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AppRun { pid: u32, started_at: u64 }

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct AppRow {
    #[serde(flatten)]
    app: OpenApp,
    is_in_front: bool,
    /// False when it was not in front since Prune was opened.
    was_used: bool,
    /// At least this long without use; never more than Prune has watched.
    idle_seconds: i64,
}

impl Activity {
    pub fn watch() -> Arc<Self> {
        let activity = Arc::new(Self { started: now(), last_used: Mutex::default(), open: Mutex::default() });
        let watching = activity.clone();
        std::thread::spawn(move || loop {
            if let (Some(pid), Ok(mut used)) = (apps::front(), watching.last_used.lock()) { used.insert(pid, now()); }
            std::thread::sleep(Duration::from_secs(1));
        });
        activity
    }

    /// The app of the last list, or None when it was not on it.
    pub fn find(&self, run: &AppRun) -> Option<OpenApp> {
        self.open.lock().ok()?.iter().find(|app| app.pid == run.pid && app.started_at == run.started_at).cloned()
    }

    fn rows(&self) -> Option<Vec<AppRow>> {
        let open = apps::open_apps()?;
        let (now, front) = (now(), apps::front());
        let mut used = self.last_used.lock().ok()?;
        used.retain(|pid, _| open.iter().any(|app| app.pid == *pid));
        *self.open.lock().ok()? = open.clone();
        Some(open.into_iter().map(|app| {
            let started = (app.started_at as i64).max(self.started);
            // A note from before this run belongs to an app that had the same pid.
            let last = used.get(&app.pid).copied().filter(|last| *last >= app.started_at as i64);
            let is_in_front = front == Some(app.pid);
            AppRow { is_in_front, was_used: last.is_some(), idle_seconds: if is_in_front { 0 } else { (now - last.unwrap_or(started).max(started)).max(0) }, app }
        }).collect())
    }
}

/// Only reads. None when Windows does not tell which apps are open.
#[tauri::command]
pub async fn open_apps(activity: State<'_, Arc<Activity>>) -> Result<Option<Vec<AppRow>>, String> {
    let activity = activity.inner().clone();
    background(move || activity.rows()).await
}

/// The icon of an open app on the last list, as `icons::read` gives it. Empty when it has none.
#[tauri::command]
pub async fn open_app_icon(run: AppRun, activity: State<'_, Arc<Activity>>) -> Result<Response, String> {
    let source = activity.find(&run).and_then(|app| app.icon);
    background(move || Response::new(source.and_then(|source| icons::read(&source)).unwrap_or_default())).await
}

/// Windows' own page, where the user turns start-up apps off.
#[tauri::command]
pub async fn open_startup_list() -> Result<(), String> {
    if !cfg!(windows) { return Err("only on Windows".into()) }
    command("explorer").arg("ms-settings:startupapps").spawn().map(|_| ()).map_err(|error| error.to_string())
}
