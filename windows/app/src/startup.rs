//! The programs that open together with Windows. Only shows them and opens Windows' own pages about them.

use crate::git::background;
use crate::{browser, tasks};
use prune_core::startup::{self, Folders, StartupItem};
use prune_core::icons;
use serde::Deserialize;
use std::sync::Mutex;
use tauri::ipc::Response;
use tauri::{AppHandle, State};

/// The last list. The window only names a line; which file or page opens is decided from here.
#[derive(Default)]
pub struct Startup(Mutex<Vec<StartupItem>>);

impl Startup {
    fn find(&self, id: &str) -> Option<StartupItem> { self.0.lock().ok()?.iter().find(|item| item.id == id).cloned() }
}

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum About { Folder, Properties, Web }

#[tauri::command]
pub async fn scan_startup(startup: State<'_, Startup>) -> Result<Vec<StartupItem>, String> {
    let folders = Folders::of_this_user().ok_or("no home folder")?;
    let items = background(move || startup::items(&folders)).await?;
    *startup.0.lock().map_err(|error| error.to_string())? = items.clone();
    Ok(items)
}

#[tauri::command]
pub async fn startup_icon(id: String, startup: State<'_, Startup>) -> Result<Response, String> {
    let source = startup.find(&id).and_then(|item| item.icon);
    background(move || Response::new(source.and_then(|source| icons::read(&source)).unwrap_or_default())).await
}

/// Nothing here starts the program itself.
#[tauri::command]
pub async fn open_startup_item(id: String, about: About, startup: State<'_, Startup>, app: AppHandle) -> Result<(), String> {
    let item = startup.find(&id).ok_or("that program was not on the last list")?;
    if let About::Web = about { return browser::open(&startup::search_page(&item)) }
    let file = item.file.filter(|file| file.is_file()).ok_or("that file is gone")?;
    match about {
        About::Properties => {
            // The page belongs to the thread that asks for it, so that has to be one that stays.
            let (tell, answer) = std::sync::mpsc::channel();
            app.run_on_main_thread(move || { let _ = tell.send(startup::show_properties(&file)); }).map_err(|error| error.to_string())?;
            let is_shown = background(move || answer.recv().unwrap_or(false)).await?;
            if is_shown { Ok(()) } else { Err("Windows did not show the page".into()) }
        }
        _ => tasks::file_window(&file).spawn().map(|_| ()).map_err(|error| error.to_string()),
    }
}
