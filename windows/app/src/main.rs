// No console window behind the app.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use prune_core::{health, usage, work};
use serde::Serialize;
use std::path::PathBuf;
use tauri::async_runtime::spawn_blocking;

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

#[tauri::command]
fn read_usage() -> Option<Reading> {
    usage::read().map(|usage| Reading { usage, health: health::score(&usage) })
}

/// Looks in the user's own folder. Only reads.
#[tauri::command]
async fn scan_work() -> Result<Work, String> {
    let home = std::env::home_dir().ok_or("no home folder")?;
    let scan = spawn_blocking(move || work::scan(&[home])).await.map_err(|error| error.to_string())?;
    let now = work::now();
    let items = scan.items.into_iter().map(|item| Row { category: item.category(now), item }).collect();
    Ok(Work { repos: scan.repos, items })
}

fn main() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![read_usage, scan_work])
        .run(tauri::generate_context!())
        .expect("Prune could not start");
}
