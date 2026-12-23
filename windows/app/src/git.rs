//! Reads for the Git screen: a project's history, one commit, its diffs, the folder right now and
//! the branches. Only the last scan decides what may be read, and nothing here writes.

use prune_core::history::{self, commit_graph, Commit, CommitDetails, DiffLine};
use prune_core::{branches, paths, working_copy};
use serde::Serialize;
use std::path::{Path, PathBuf};
use tauri::async_runtime::spawn_blocking;
use tauri::State;

use crate::Scanned;

/// One page of the history, as the Mac loads it. The one extra commit tells whether older ones exist.
const PAGE: usize = 300;
/// A page per press adds up; the window never needs more than this at once.
const MOST: usize = 3_000;

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct History {
    commits: Vec<Commit>,
    rows: Vec<commit_graph::Row>,
    has_more: bool,
}

/// The folder as the screen shows it: each file carries the core's own answer on whether it may hold
/// a password, because that rule is not a field of the struct.
#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Folder {
    branch: Option<String>,
    head: String,
    files: Vec<ShownFile>,
    author: Option<String>,
    remote: Option<String>,
    is_published: bool,
    ahead: usize,
    behind: usize,
    is_unfinished: bool,
    main_branch: Option<String>,
    can_request: bool,
}

#[derive(Serialize)]
#[serde(rename_all = "camelCase")]
struct ShownFile {
    path: String,
    kind: working_copy::ChangedKind,
    may_hold_secrets: bool,
}

impl Folder {
    fn of(copy: working_copy::WorkingCopy) -> Folder {
        Folder {
            files: copy.files.iter().map(|file| ShownFile { path: file.path.clone(), kind: file.kind, may_hold_secrets: file.may_hold_secrets() }).collect(),
            branch: copy.branch,
            head: copy.head,
            author: copy.author,
            remote: copy.remote,
            is_published: copy.is_published,
            ahead: copy.ahead,
            behind: copy.behind,
            is_unfinished: copy.is_unfinished,
            main_branch: copy.main_branch,
            can_request: copy.request_page.is_some(),
        }
    }
}

/// A folder may be read only when the last scan found it, as a project or as one of its worktrees.
pub fn accepted(scanned: &Scanned, repo: &Path) -> Result<PathBuf, String> {
    let scan = scanned.0.lock().map_err(|error| error.to_string())?;
    let key = paths::key(repo);
    let known = scan.repos.iter().any(|known| paths::key(known) == key)
        || scan.items.iter().any(|item| paths::key(&item.worktree.path) == key);
    if !known {
        return Err("that folder is not a project from the last scan".into());
    }
    Ok(repo.to_path_buf())
}

/// SHA-1 and SHA-256 hashes, nothing else, so no option can stand where a commit belongs.
fn is_hash(hash: &str) -> bool {
    matches!(hash.len(), 40 | 64) && hash.chars().all(|character| character.is_ascii_hexdigit())
}

pub async fn background<T: Send + 'static>(work: impl FnOnce() -> T + Send + 'static) -> Result<T, String> {
    spawn_blocking(work).await.map_err(|error| error.to_string())
}

fn no_git() -> String { "git cannot read this project".into() }

#[tauri::command]
pub async fn git_history(scanned: State<'_, Scanned>, repo: PathBuf, limit: Option<usize>) -> Result<History, String> {
    let repo = accepted(&scanned, &repo)?;
    let limit = limit.unwrap_or(PAGE).clamp(1, MOST);
    let mut commits = background(move || history::commits(&repo, limit + 1)).await?
        .ok_or_else(no_git)?;
    let has_more = commits.len() > limit;
    commits.truncate(limit);
    let rows = commit_graph::rows(&commits.iter().map(|commit| (commit.hash.clone(), commit.parents.clone())).collect::<Vec<_>>());
    Ok(History { commits, rows, has_more })
}

#[tauri::command]
pub async fn git_commit(scanned: State<'_, Scanned>, repo: PathBuf, hash: String) -> Result<CommitDetails, String> {
    let repo = accepted(&scanned, &repo)?;
    if !is_hash(&hash) {
        return Err("that is not a commit number".into());
    }
    background(move || history::details(&hash, &repo)).await?
        .ok_or_else(|| "git cannot read this commit".into())
}

/// None when the change is bigger than the screen draws.
#[tauri::command]
pub async fn git_commit_diff(scanned: State<'_, Scanned>, repo: PathBuf, hash: String, file: String) -> Result<Option<Vec<DiffLine>>, String> {
    let repo = accepted(&scanned, &repo)?;
    if !is_hash(&hash) {
        return Err("that is not a commit number".into());
    }
    background(move || {
        let details = history::details(&hash, &repo).ok_or("git cannot read this commit")?;
        let changed = details.files.iter().find(|changed| changed.path == file).ok_or("that file is not in this commit")?;
        // A binary file counts as nothing, and git then prints "Binary files differ".
        if changed.added.unwrap_or(0) as usize + changed.removed.unwrap_or(0) as usize > history::LARGEST_DIFF {
            return Ok(None);
        }
        Ok(history::diff(changed, &hash, &repo))
    }).await?
}

#[tauri::command]
pub async fn git_working_copy(scanned: State<'_, Scanned>, repo: PathBuf) -> Result<Folder, String> {
    let repo = accepted(&scanned, &repo)?;
    background(move || working_copy::read(&repo).map(Folder::of)).await?
        .ok_or_else(|| "git cannot read this folder".into())
}

/// None when the file is too big to draw.
#[tauri::command]
pub async fn git_file_diff(scanned: State<'_, Scanned>, repo: PathBuf, path: String) -> Result<Option<Vec<DiffLine>>, String> {
    let repo = accepted(&scanned, &repo)?;
    background(move || {
        // Read again, so only a file git lists now is opened.
        let copy = working_copy::read(&repo).ok_or("git cannot read this folder")?;
        let file = copy.files.iter().find(|file| file.path == path).ok_or("that file has not changed")?;
        Ok(working_copy::diff(file, &repo))
    }).await?
}

#[tauri::command]
pub async fn git_branches(scanned: State<'_, Scanned>, repo: PathBuf) -> Result<Vec<branches::Branch>, String> {
    let repo = accepted(&scanned, &repo)?;
    background(move || branches::branches(&repo)).await?
        .ok_or_else(no_git)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::Scan;
    use prune_core::work::{WorkItem, WorkState, Worktree};

    fn task() -> WorkItem {
        WorkItem {
            repo: "/code/app".into(),
            worktree: Worktree { path: "/code/task".into(), head: String::new(), branch: None, is_main: false, is_prunable: false, is_locked: false },
            state: WorkState::Detached,
            uncommitted_files: None,
            last_commit: None,
            local_only_files: None,
            running_program: None,
        }
    }

    #[test]
    fn reads_only_a_project_or_worktree_of_the_last_scan() {
        let scanned = Scanned::default();
        *scanned.0.lock().unwrap() = Scan { repos: vec!["/code/app".into()], items: vec![task()] };
        assert!(accepted(&scanned, Path::new("/code/app")).is_ok());
        assert!(accepted(&scanned, Path::new("/code/task")).is_ok());
        assert!(accepted(&scanned, Path::new("/code/other")).is_err());
        // A folder whose name merely starts the same way is another folder.
        assert!(accepted(&scanned, Path::new("/code/app-two")).is_err());
    }

    #[test]
    fn a_commit_number_is_forty_or_sixty_four_hex_digits() {
        assert!(is_hash(&"a".repeat(40)));
        assert!(is_hash(&"0f".repeat(32)));
        assert!(!is_hash(&"a".repeat(39)));
        assert!(!is_hash(&"a".repeat(41)));
        assert!(!is_hash(&"a".repeat(65)));
        assert!(!is_hash(&"g".repeat(40)));
        // Nothing that git could read as an option may stand where the commit belongs.
        assert!(!is_hash("--all"));
        assert!(!is_hash("HEAD"));
    }
}
