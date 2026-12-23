//! What the buttons on the Git screen do. The window names a folder of the last scan and says what it saw;
//! files and branches are looked up here again, so nothing the window sends reaches git as it is.

use crate::git::{accepted, background};
use crate::Scanned;
use prune_core::branches::{self, branches};
use prune_core::git_writer::{self, GitOutcome};
use prune_core::shell::command;
use prune_core::working_copy::{self, WorkingCopy};
use serde::Deserialize;
use std::path::{Path, PathBuf};
use tauri::State;

/// The project as the screen showed it when the button was pressed.
#[derive(Deserialize)]
pub struct Seen { branch: Option<String>, head: String, remote: Option<String> }

impl Seen {
    fn still(&self, folder: &Path) -> Option<WorkingCopy> {
        working_copy::read(folder).filter(|now| now.branch == self.branch && now.head == self.head && now.remote == self.remote)
    }
}

#[tauri::command]
pub async fn git_commit_files(scanned: State<'_, Scanned>, folder: PathBuf, seen: Seen, files: Vec<String>, summary: String, body: String) -> Result<GitOutcome, String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || {
        let Some(copy) = seen.still(&folder) else { return GitOutcome::ChangedMeanwhile };
        let chosen: Vec<_> = copy.files.iter().filter(|file| files.contains(&file.path)).cloned().collect();
        if chosen.len() != files.len() || summary.trim().is_empty() { return GitOutcome::ChangedMeanwhile }
        git_writer::commit(&chosen, summary.trim(), &body, &copy)
    }).await
}

/// Called only after the question that names the server and the branch.
#[tauri::command]
pub async fn git_push(scanned: State<'_, Scanned>, folder: PathBuf, seen: Seen) -> Result<GitOutcome, String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || seen.still(&folder).map_or(GitOutcome::ChangedMeanwhile, |copy| git_writer::push(&copy))).await
}

#[tauri::command]
pub async fn git_update(scanned: State<'_, Scanned>, folder: PathBuf, seen: Seen) -> Result<GitOutcome, String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || seen.still(&folder).map_or(GitOutcome::ChangedMeanwhile, |copy| git_writer::update(&copy))).await
}

#[tauri::command]
pub async fn git_switch(scanned: State<'_, Scanned>, folder: PathBuf, seen: Seen, branch: String) -> Result<GitOutcome, String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || {
        let Some(copy) = seen.still(&folder) else { return GitOutcome::ChangedMeanwhile };
        let known = branches(&folder).unwrap_or_default().into_iter().find(|known| known.name == branch);
        known.map_or(GitOutcome::ChangedMeanwhile, |branch| git_writer::switch_to(&branch, &copy))
    }).await
}

#[tauri::command]
pub async fn git_create_branch(scanned: State<'_, Scanned>, folder: PathBuf, seen: Seen, text: String) -> Result<GitOutcome, String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || seen.still(&folder).map_or(GitOutcome::ChangedMeanwhile, |copy| git_writer::create(&branches::name(&text), &copy))).await
}

/// The filled-in form for a pull request, in the user's browser. The address is worked out here and never comes from the window.
#[tauri::command]
pub async fn git_open_request(scanned: State<'_, Scanned>, folder: PathBuf) -> Result<(), String> {
    let folder = accepted(&scanned, &folder)?;
    background(move || {
        let page = working_copy::read(&folder).and_then(|copy| copy.request_page).filter(|page| page.starts_with("https://")).ok_or("no page for this branch")?;
        // Hands the address straight to the browser, without a shell that would read it.
        let mut browser = if cfg!(windows) { command("rundll32") } else { command("open") };
        if cfg!(windows) { browser.arg("url.dll,FileProtocolHandler"); }
        browser.arg(page).spawn().map(|_| ()).map_err(|error| error.to_string())
    }).await?
}
