// No console window behind the app.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod browser;
mod disk;
mod git;
mod git_write;
mod installed;
mod optimize;

use prune_core::caches::{self, Places};
use prune_core::cleaner::{self, Outcome};
use prune_core::folder_size::FolderSize;
use prune_core::{apps, disk_map, health, paths, processes, uninstaller, usage, work};
use installed::Installed;
use optimize::{Activity, AppRun};
use serde::Serialize;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};
use std::time::Duration;
use tauri::async_runtime::spawn_blocking;
use tauri::State;

#[derive(Serialize)]
struct Reading { usage: usage::SystemUsage, health: health::HealthScore }

#[derive(Serialize)]
struct Row {
    #[serde(flatten)]
    item: work::WorkItem,
    category: work::WorkCategory,
}

#[derive(Serialize)]
struct Work { repos: Vec<PathBuf>, items: Vec<Row> }

/// The last scan. The window only names what to remove or read; what it may be is decided from here.
#[derive(Default)]
pub struct Scan {
    pub repos: Vec<PathBuf>,
    pub items: Vec<work::WorkItem>,
}

#[derive(Default)]
pub struct Scanned(Mutex<Scan>);

#[derive(Serialize)]
struct Finished { path: PathBuf, bytes: i64 }

#[derive(Serialize)]
struct FoundCache { id: &'static str, name: &'static str, path: PathBuf, bytes: i64 }

#[derive(Serialize)]
struct Cleanable { worktrees: Vec<Finished>, caches: Vec<FoundCache> }

#[derive(Serialize)]
struct Ran { id: String, outcome: Outcome }

#[tauri::command]
fn read_usage() -> Option<Reading> {
    usage::read().map(|usage| Reading { usage, health: health::score(&usage) })
}

/// Looks in the user's own folder. Only reads.
#[tauri::command]
async fn scan_work(scanned: State<'_, Scanned>) -> Result<Work, String> {
    let home = std::env::home_dir().ok_or("no home folder")?;
    let scan = spawn_blocking(move || work::scan(&[home])).await.map_err(|error| error.to_string())?;
    *scanned.0.lock().map_err(|error| error.to_string())? = Scan { repos: scan.repos.clone(), items: scan.items.clone() };
    let now = work::now();
    let items = scan.items.into_iter().map(|item| Row { category: item.category(now), item }).collect();
    Ok(Work { repos: scan.repos, items })
}

/// How much the finished tasks of the last scan and the known caches take. Only reads.
#[tauri::command]
async fn scan_clean(scanned: State<'_, Scanned>) -> Result<Cleanable, String> {
    let items = scanned.0.lock().map_err(|error| error.to_string())?.items.clone();
    let places = Places::of_this_user().ok_or("no home folder")?;
    spawn_blocking(move || {
        let now = work::now();
        let worktrees = items.iter()
            .filter(|item| !item.worktree.is_main && item.category(now) == work::WorkCategory::Done)
            .map(|item| Finished { path: item.worktree.path.clone(), bytes: FolderSize::measure(&item.worktree.path).freeable() }).collect();
        // Without the list of open programs no cache is offered.
        let caches = processes::all().map_or(vec![], |open| caches::ALL.iter().map(|cache| {
            let mut size = FolderSize::default();
            for path in cache.contents(&places, &open) { size.add(FolderSize::measure(&path)) }
            FoundCache { id: cache.id, name: cache.name, path: cache.place(&places), bytes: size.freeable() }
        }).filter(|cache| cache.bytes > 0).collect());
        Cleanable { worktrees, caches }
    }).await.map_err(|error| error.to_string())
}

/// Closes apps, starts uninstallers and deletes. Called only from the plan, after the user confirmed.
#[tauri::command]
async fn run_plan(
    worktrees: Vec<PathBuf>, caches: Vec<String>, close: Vec<AppRun>, uninstall: Vec<String>,
    scanned: State<'_, Scanned>, activity: State<'_, Arc<Activity>>, installed: State<'_, Installed>,
) -> Result<Vec<Ran>, String> {
    let items = scanned.0.lock().map_err(|error| error.to_string())?.items.clone();
    let places = Places::of_this_user().ok_or("no home folder")?;
    let close: Vec<_> = close.iter().filter_map(|run| activity.find(run)).collect();
    let uninstall: Vec<_> = uninstall.iter().filter_map(|id| installed.find(id)).collect();
    let app_places = disk_map::Places::of_this_user().ok_or("no home folder")?;
    spawn_blocking(move || {
        // Together, because one app may sit waiting for an answer from the user. Before the caches, which skip open apps.
        let mut results: Vec<Ran> = std::thread::scope(|scope| {
            let closing: Vec<_> = close.iter().map(|app| (app, scope.spawn(|| apps::close(app, Duration::from_secs(20))))).collect();
            closing.into_iter().filter_map(|(app, outcome)| Some(Ran { id: format!("app:{}", app.pid), outcome: outcome.join().ok()? })).collect()
        });
        // One at a time, because each shows a window with questions.
        for app in uninstall { results.push(Ran { id: format!("uninstall:{}", app.id), outcome: uninstaller::uninstall(&app, &app_places) }) }
        for path in worktrees {
            let Some(item) = items.iter().find(|item| paths::key(&item.worktree.path) == paths::key(&path)) else { continue };
            results.push(Ran { id: path.to_string_lossy().into_owned(), outcome: cleaner::remove_worktree(item) });
        }
        for id in caches {
            let Some(cache) = caches::find(&id) else { continue };
            results.push(Ran { outcome: cleaner::clean(cache, &places), id });
        }
        results
    }).await.map_err(|error| error.to_string())
}

fn main() {
    tauri::Builder::default()
        .manage(Scanned::default())
        .manage(Activity::watch())
        .manage(disk::Listed::default())
        .manage(Installed::default())
        .invoke_handler(tauri::generate_handler![
            read_usage, scan_work, scan_clean, run_plan, optimize::open_apps, optimize::open_startup_list, installed::scan_installed, installed::open_app_settings, browser::open_feedback, browser::send_feedback,
            disk::read_disk_map, disk::read_disk_contents,
            git::git_history, git::git_commit, git::git_commit_diff, git::git_working_copy, git::git_file_diff, git::git_branches,
            git_write::git_commit_files, git_write::git_push, git_write::git_update, git_write::git_switch, git_write::git_create_branch,
            git_write::git_open_request,
        ])
        .run(tauri::generate_context!())
        .expect("Prune could not start");
}
