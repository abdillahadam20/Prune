//! Reads for the Git screen: a project's history, one commit, its diffs, the folder right now and
//! the branches. Only the last scan decides what may be read, and nothing here writes.

use prune_core::history::{self, commit_graph, BranchCommits, BranchLine, Commit, CommitDetails, DiffLine};
use prune_core::{branches, paths, working_copy};
use serde::{Deserialize, Serialize};
use std::collections::HashSet;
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
    /// The commit of the main branch this one started from.
    start: Option<Start>,
    /// Those that are only on this PC.
    unpushed: Vec<String>,
    has_more: bool,
}

#[derive(Serialize)]
pub struct Start { commit: Commit, graph: commit_graph::Row }

/// One branch as `git_lines` told it.
#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Line { tip: String, is_own: bool }

impl History {
    fn of(read: BranchCommits, limit: usize, unpushed: HashSet<String>, is_one_branch: bool) -> History {
        let BranchCommits { own: mut commits, start } = read;
        let has_more = commits.len() > limit;
        commits.truncate(limit);
        let start = if has_more { None } else { start };
        let known: HashSet<&str> = commits.iter().map(|commit| commit.hash.as_str()).collect();
        let mut links: Vec<(String, Vec<String>)> = commits.iter().map(|commit| {
            let parents = match &start {
                _ if !is_one_branch => commit.parents.clone(),
                // Without a start this is the main line, where every commit follows from the one below it.
                None => commit.parents.iter().take(1).cloned().collect(),
                Some(start) => {
                    let inside: Vec<String> = commit.parents.iter().filter(|parent| known.contains(parent.as_str())).cloned().collect();
                    // Lines into main all end at the one commit of it that is shown.
                    if inside.is_empty() { vec![start.hash.clone()] } else { inside }
                }
            };
            (commit.hash.clone(), parents)
        }).collect();
        links.extend(start.iter().map(|start| (start.hash.clone(), vec![])));
        let mut rows = commit_graph::rows(&links);
        let start = start.and_then(|commit| rows.pop().map(|graph| Start { commit, graph }));
        let unpushed = commits.iter().filter(|commit| unpushed.contains(&commit.hash)).map(|commit| commit.hash.clone()).collect();
        History { commits, rows, start, unpushed, has_more }
    }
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

/// The project's branches, each held against the main one.
#[tauri::command]
pub async fn git_lines(scanned: State<'_, Scanned>, repo: PathBuf) -> Result<Vec<BranchLine>, String> {
    let repo = accepted(&scanned, &repo)?;
    background(move || history::lines(&repo)).await?
        .ok_or_else(no_git)
}

/// One branch, or everything without one.
#[tauri::command]
pub async fn git_history(scanned: State<'_, Scanned>, repo: PathBuf, line: Option<Line>, limit: Option<usize>) -> Result<History, String> {
    let repo = accepted(&scanned, &repo)?;
    if line.as_ref().is_some_and(|line| !is_hash(&line.tip)) {
        return Err("that is not a commit number".into());
    }
    let limit = limit.unwrap_or(PAGE).clamp(1, MOST);
    background(move || {
        let read = match &line {
            Some(line) => history::branch_commits(&line.tip, line.is_own, &repo, limit + 1),
            None => history::commits(&repo, limit + 1).map(|own| BranchCommits { own, start: None }),
        };
        read.map(|read| History::of(read, limit, history::unpushed(&repo), line.is_some()))
    }).await?
        .ok_or_else(no_git)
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

/// Its page on GitHub or GitLab, in the user's browser. The address is worked out here and never comes from the window.
#[tauri::command]
pub async fn git_open_commit(scanned: State<'_, Scanned>, repo: PathBuf, hash: String) -> Result<(), String> {
    let repo = accepted(&scanned, &repo)?;
    if !is_hash(&hash) {
        return Err("that is not a commit number".into());
    }
    background(move || {
        let page = history::details(&hash, &repo).and_then(|details| details.page).filter(|page| page.starts_with("https://")).ok_or("no page for this commit")?;
        crate::browser::open(&page)
    }).await?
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
            created_at: None,
            has_only_main_files: false,
            holder: None,
            own_branch: None,
            servers: vec![],
            pull_request: None,
        }
    }

    #[test]
    fn reads_only_a_project_or_worktree_of_the_last_scan() {
        let scanned = Scanned::default();
        *scanned.0.lock().unwrap() = Scan { repos: vec!["/code/app".into()], items: vec![task()], ..Scan::default() };
        assert!(accepted(&scanned, Path::new("/code/app")).is_ok());
        assert!(accepted(&scanned, Path::new("/code/task")).is_ok());
        assert!(accepted(&scanned, Path::new("/code/other")).is_err());
        // A folder whose name merely starts the same way is another folder.
        assert!(accepted(&scanned, Path::new("/code/app-two")).is_err());
    }

    fn commit(hash: &str, parents: &[&str]) -> Commit {
        Commit { hash: hash.into(), parents: parents.iter().map(|parent| parent.to_string()).collect(), author: String::new(), date: 0, subject: String::new(), refs: vec![], file_count: None }
    }

    #[test]
    fn a_branch_ends_at_the_commit_it_started_from() {
        // "merge" brought main in, so its second parent is not one of the branch's own commits.
        let own = vec![commit("merge", &["one", "later"]), commit("one", &["old"])];
        let read = || BranchCommits { own: own.clone(), start: Some(commit("later", &["old"])) };
        let history = History::of(read(), 5, HashSet::from(["merge".into(), "elsewhere".into()]), true);
        assert_eq!((history.commits.len(), history.rows.len(), history.has_more), (2, 2, false));
        assert_eq!(history.unpushed, ["merge"]);
        assert!(history.rows.iter().all(|row| row.lane == 0 && row.outgoing == [0]));
        assert_eq!(history.start.unwrap().graph.incoming, [0]);
        // With older commits still to come, where it started is not known yet.
        let short = History::of(read(), 1, HashSet::new(), true);
        assert!(short.has_more && short.start.is_none() && short.rows.len() == 1);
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
