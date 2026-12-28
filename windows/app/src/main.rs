// No console window behind the app.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod browse;
mod browser;
mod device;
mod disk;
mod git;
mod git_write;
mod installed;
mod optimize;
mod startup;
mod tasks;
mod update;

use prune_core::caches::{self, Places};
use prune_core::cleaner::{self, Outcome};
use prune_core::folder_size::FolderSize;
use prune_core::folders::{self, ChosenFolder, FolderWork};
use prune_core::pull_requests::is_on_github;
use prune_core::{apps, disk_map, docker, health, parallel, paths, processes, uninstaller, usage, work};
use browse::{Browsed, ChosenFile};
use prune_core::folder_contents::Guard;
use installed::Installed;
use optimize::{Activity, AppRun};
use serde::{Deserialize, Serialize};
use std::path::PathBuf;
use std::collections::HashSet;
use std::sync::{Arc, Mutex, MutexGuard};
use std::time::Duration;
use tauri::async_runtime::spawn_blocking;
use tauri::State;

#[derive(Serialize)]
struct Reading { usage: usage::SystemUsage, health: health::HealthScore, cpu: Option<usage::CpuTicks> }

#[derive(Serialize)]
struct Row {
    #[serde(flatten)]
    item: work::WorkItem,
    category: work::WorkCategory,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct Work {
    repos: Vec<PathBuf>,
    items: Vec<Row>,
    /// Worked in lately and not under git.
    folders: Vec<FolderWork>,
    /// The folders the user chose, in their order.
    chosen: Vec<ChosenFolder>,
    /// Folders to look through: the usual ones, unless the user said not to look there, and those they chose.
    places: Vec<PathBuf>,
    /// At least one task is of a project on GitHub.
    has_github: bool,
}

/// The last scan. The window only names what to remove or read; what it may be is decided from here.
#[derive(Default)]
pub struct Scan {
    pub repos: Vec<PathBuf>,
    pub items: Vec<work::WorkItem>,
    /// Those in the chosen folders too.
    pub folders: Vec<FolderWork>,
    /// Folders the user may look through.
    pub places: Vec<PathBuf>,
    /// Projects in the folders the user chose. Listed too, so their size is wanted.
    pub chosen_repos: Vec<PathBuf>,
    /// Containers, volumes and images the window last saw, as they were then.
    pub docker: Vec<docker::Thing>,
    /// Pages of the user's own pull requests, from GitHub's last answer.
    pub own_pages: Vec<String>,
}

#[derive(Default)]
pub struct Scanned(Mutex<Scan>);

impl Scanned {
    pub fn read(&self) -> Result<MutexGuard<'_, Scan>, String> { self.0.lock().map_err(|error| error.to_string()) }
}

#[derive(Serialize)]
struct TaskSize { path: PathBuf, bytes: i64 }

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct FoundCache { id: &'static str, name: &'static str, is_tool: bool, starts_ticked: bool, path: PathBuf, bytes: i64 }

#[derive(Serialize)]
struct Cleanable { worktrees: Vec<TaskSize>, caches: Vec<FoundCache>, docker: Option<docker::Contents> }

#[derive(Serialize)]
struct Checked { repos: Vec<PathBuf>, items: Vec<Row> }

#[derive(Serialize)]
struct Ran { id: String, outcome: Outcome }

#[tauri::command]
fn read_usage() -> Option<Reading> {
    usage::read().map(|usage| Reading { usage, health: health::score(&usage), cpu: usage::cpu() })
}

/// Looks in the user's own folder, unless they said not to, and in the folders they chose. Only reads.
#[tauri::command]
async fn scan_work(scanned: State<'_, Scanned>, searches_home: bool, chosen: Vec<PathBuf>) -> Result<Work, String> {
    let home = std::env::home_dir().ok_or("no home folder")?;
    let now = work::now();
    let (scan, folders, chosen, places, has_github) = spawn_blocking(move || {
        let roots = chosen;
        let off_limits = folders::off_limits();
        let looked: Vec<PathBuf> = searches_home.then_some(home).into_iter().chain(roots.iter().cloned()).collect();
        let scan = work::scan(&looked);
        let folders = if searches_home { folders::recent(&folders::places(), &scan.repos, now) } else { vec![] };
        let mut places: Vec<PathBuf> = if searches_home { folders::places().into_iter().map(|place| place.path).collect() } else { vec![] };
        for root in &roots { if !places.iter().any(|place| paths::key(place) == paths::key(root)) { places.push(root.clone()) } }
        let chosen: Vec<ChosenFolder> = roots.iter().map(|root| folders::chosen(root, &scan.repos, &off_limits, now)).collect();
        let projects: HashSet<_> = scan.items.iter().filter(|item| !item.worktree.is_main).map(|item| &item.repo).collect();
        let has_github = projects.into_iter().any(|repo| is_on_github(repo));
        (scan, folders, chosen, places, has_github)
    }).await.map_err(|error| error.to_string())?;
    let mut last = scanned.read()?;
    *last = Scan { repos: scan.repos.clone(), items: scan.items.clone(), folders: folders.iter().chain(chosen.iter().flat_map(|found| &found.folders)).cloned().collect(), places: places.clone(), chosen_repos: chosen.iter().flat_map(|found| found.repos.iter().cloned()).collect(), docker: std::mem::take(&mut last.docker), own_pages: std::mem::take(&mut last.own_pages) };
    Ok(Work { repos: scan.repos, items: rows(scan.items), folders, chosen, places, has_github })
}

fn rows(items: Vec<work::WorkItem>) -> Vec<Row> {
    let now = work::now();
    items.into_iter().map(|item| Row { category: item.category(now), item }).collect()
}

/// Only the tasks again, which takes seconds. What GitHub told about them stays. Only reads.
#[tauri::command]
async fn check_work(scanned: State<'_, Scanned>, searches_home: bool, chosen: Vec<PathBuf>) -> Result<Checked, String> {
    let home = std::env::home_dir().ok_or("no home folder")?;
    let mut found = spawn_blocking(move || work::scan(&searches_home.then_some(home).into_iter().chain(chosen).collect::<Vec<_>>())).await.map_err(|error| error.to_string())?;
    let mut last = scanned.read()?;
    for item in &mut found.items {
        item.pull_request = last.items.iter().find(|old| paths::key(&old.worktree.path) == paths::key(&item.worktree.path)).and_then(|old| old.pull_request.clone());
    }
    last.repos = found.repos.clone();
    last.items = found.items.clone();
    Ok(Checked { repos: found.repos, items: rows(found.items) })
}

/// How much the tasks of the last scan and the known caches take. Only reads.
#[tauri::command]
async fn scan_clean(scanned: State<'_, Scanned>) -> Result<Cleanable, String> {
    let (items, shown) = { let scan = scanned.read()?; (scan.items.clone(), scan.chosen_repos.clone()) };
    let places = Places::of_this_user().ok_or("no home folder")?;
    let found = spawn_blocking(move || {
        // Beside the rest, because Docker can take a while to answer.
        let docker = std::thread::spawn(docker::contents);
        let shown: Vec<PathBuf> = items.into_iter().filter(|item| !item.worktree.is_main || shown.contains(&item.repo)).map(|item| item.worktree.path).collect();
        let worktrees = parallel::each(&shown, parallel::SIZES, |path| TaskSize { path: path.clone(), bytes: FolderSize::measure(path).freeable() });
        // Without the list of open programs no cache is offered.
        let mut caches: Vec<FoundCache> = processes::all().map_or(vec![], |open| parallel::each(caches::ALL, parallel::SIZES, |cache| {
            let mut size = FolderSize::default();
            for path in cache.contents(&places, &open) { size.add(FolderSize::measure(&path)) }
            FoundCache { id: cache.id, name: cache.name, is_tool: cache.is_tool(), starts_ticked: true, path: cache.place(&places), bytes: size.freeable() }
        }).into_iter().filter(|cache| cache.bytes > 0).collect());
        let docker = docker.join().ok().flatten();
        caches.extend(docker.iter().flat_map(docker::Contents::parts)
            .map(|(part, bytes)| FoundCache { id: part.id(), name: "Docker", is_tool: true, starts_ticked: part.starts_ticked(), path: PathBuf::new(), bytes }));
        Cleanable { worktrees, caches, docker }
    }).await.map_err(|error| error.to_string())?;
    keep_docker(&scanned, found.docker.as_ref())?;
    Ok(found)
}

fn keep_docker(scanned: &Scanned, found: Option<&docker::Contents>) -> Result<(), String> {
    scanned.read()?.docker = found.map(|found| found.things().cloned().collect()).unwrap_or_default();
    Ok(())
}

/// What a cache would lose. Only reads, and only caches Prune knows.
#[tauri::command]
async fn read_cache(id: String) -> Result<Vec<caches::Entry>, String> {
    let places = Places::of_this_user().ok_or("no home folder")?;
    let cache = caches::find(&id).ok_or("not a cache Prune knows")?;
    spawn_blocking(move || processes::all().map_or(vec![], |open| cache.entries(&places, &open))).await.map_err(|error| error.to_string())
}

#[tauri::command]
async fn read_docker(scanned: State<'_, Scanned>) -> Result<Option<docker::Contents>, String> {
    let found = spawn_blocking(docker::contents).await.map_err(|error| error.to_string())?;
    keep_docker(&scanned, found.as_ref())?;
    Ok(found)
}

#[tauri::command]
async fn show_cache(id: String) -> Result<(), String> {
    let place = caches::find(&id).ok_or("not a cache Prune knows")?.place(&Places::of_this_user().ok_or("no home folder")?);
    if !place.is_dir() { return Err("that folder is gone".into()) }
    spawn_blocking(move || tasks::show_folder(&place)).await.map_err(|error| error.to_string())?
}

/// What the question showed when the user confirmed.
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct Chosen {
    worktrees: Vec<PathBuf>,
    /// Not finished. `is_permanent` counts for these, for `folders` and for `files`.
    tasks: Vec<PathBuf>,
    /// Without git.
    folders: Vec<PathBuf>,
    /// Ticked while looking through a folder.
    files: Vec<ChosenFile>,
    is_permanent: bool,
    caches: Vec<String>,
    /// Picked one by one.
    docker: Vec<ChosenThing>,
    close: Vec<AppRun>,
    uninstall: Vec<ChosenApp>,
}

#[derive(Deserialize)]
struct ChosenThing { kind: docker::Kind, id: String }

#[derive(Deserialize)]
struct ChosenApp {
    id: String,
    /// The folders that stayed ticked in the question.
    leftovers: Vec<PathBuf>,
}

/// Closes apps, starts uninstallers and deletes. Called only from the plan, after the user confirmed.
#[tauri::command]
async fn run_plan(
    chosen: Chosen,
    scanned: State<'_, Scanned>, activity: State<'_, Arc<Activity>>, installed: State<'_, Installed>, browsed: State<'_, Browsed>,
) -> Result<Vec<Ran>, String> {
    let Chosen { worktrees, tasks, folders, files, is_permanent, caches, docker, close, uninstall } = chosen;
    let (items, known_folders, known_things) = { let scan = scanned.read()?; (scan.items.clone(), scan.folders.clone(), scan.docker.clone()) };
    // Containers first, because they hold on to volumes and images.
    let mut things: Vec<docker::Thing> = known_things.into_iter().filter(|thing| docker.iter().any(|chosen| chosen.kind == thing.kind && chosen.id == thing.id)).collect();
    things.sort_by_key(|thing| thing.kind);
    let places = Places::of_this_user().ok_or("no home folder")?;
    let files = browsed.chosen(&files);
    let guard = Guard::of_this_user().ok_or("no home folder")?;
    let close: Vec<_> = close.iter().filter_map(|run| activity.find(run)).collect();
    let uninstall: Vec<_> = uninstall.into_iter().filter_map(|chosen| Some((installed.find(&chosen.id)?, chosen.leftovers))).collect();
    let app_places = disk_map::Places::of_this_user().ok_or("no home folder")?;
    spawn_blocking(move || {
        // Together, because one app may sit waiting for an answer from the user. Before the caches, which skip open apps.
        let mut results: Vec<Ran> = std::thread::scope(|scope| {
            let closing: Vec<_> = close.iter().map(|app| (app, scope.spawn(|| apps::close(app, Duration::from_secs(20))))).collect();
            closing.into_iter().filter_map(|(app, outcome)| Some(Ran { id: format!("app:{}", app.pid), outcome: outcome.join().ok()? })).collect()
        });
        // One at a time, because each shows a window with questions.
        for (app, leftovers) in uninstall { results.push(Ran { id: format!("uninstall:{}", app.id), outcome: uninstaller::close_and_uninstall(&app, &leftovers, &app_places) }) }
        for path in worktrees {
            let Some(item) = items.iter().find(|item| paths::key(&item.worktree.path) == paths::key(&path)) else { continue };
            results.push(Ran { id: path.to_string_lossy().into_owned(), outcome: cleaner::remove_worktree(item) });
        }
        let way = if is_permanent { cleaner::Way::Permanent } else { cleaner::Way::RecycleBin };
        for path in tasks {
            let Some(item) = items.iter().find(|item| paths::key(&item.worktree.path) == paths::key(&path)) else { continue };
            results.push(Ran { id: format!("task:{}", path.to_string_lossy()), outcome: cleaner::remove_open_task(item, way) });
        }
        for path in folders {
            let Some(folder) = known_folders.iter().find(|folder| paths::key(&folder.path) == paths::key(&path)) else { continue };
            results.push(Ran { id: format!("folder:{}", path.to_string_lossy()), outcome: cleaner::remove_folder(folder, way) });
        }
        for file in files { results.push(Ran { id: format!("file:{}", file.path.to_string_lossy()), outcome: cleaner::remove_entry(&file, way, &guard) }) }
        for thing in things {
            let kind = match thing.kind { docker::Kind::Container => "container", docker::Kind::Volume => "volume", docker::Kind::Image => "image" };
            results.push(Ran { id: format!("thing:{kind}:{}", thing.id), outcome: docker::delete(&thing) });
        }
        for id in caches {
            if let Some(part) = docker::find(&id) { results.push(Ran { outcome: docker::clean(part), id }); continue }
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
        .manage(Browsed::default())
        .manage(startup::Startup::default())
        .manage(update::Found::default())
        .invoke_handler(tauri::generate_handler![
            read_usage, scan_work, check_work, scan_clean, read_cache, read_docker, show_cache, run_plan, optimize::open_apps, optimize::open_startup_list, optimize::open_app_icon, installed::scan_installed, installed::installed_icon, installed::open_app_settings, browser::open_feedback, browser::open_support, browser::send_feedback,
            tasks::work_details, tasks::load_pull_requests, tasks::forget_pull_requests, tasks::open_pull_request, tasks::open_work, tasks::open_server, tasks::tools, tasks::open_with, tasks::choose_folders,
            browse::read_folder, browse::show_entry, browse::read_thumbnail,
            startup::scan_startup, startup::startup_icon, startup::open_startup_item, device::read_device, device::read_disk_states,
            disk::read_drives, disk::read_disk_map, disk::read_disk_contents,
            git::git_lines, git::git_history, git::git_commit, git::git_open_commit, git::git_commit_diff, git::git_working_copy, git::git_file_diff, git::git_branches,
            git_write::git_commit_files, git_write::git_push, git_write::git_update, git_write::git_switch, git_write::git_create_branch,
            git_write::git_open_request,
            update::app_version, update::check_update, update::download_update, update::start_update, update::open_release_page,
        ])
        .run(tauri::generate_context!())
        .expect("Prune could not start");
}
