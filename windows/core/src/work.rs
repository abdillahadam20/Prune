//! Git worktrees and how far along each of them is. Only reads.

use crate::{parallel, paths};
use crate::processes::{self, RunningProcess};
use crate::pull_requests::PullRequest;
use crate::servers::{self, RunningServer};
use crate::shell::{git, git_status, git_succeeds};
use serde::Serialize;
use std::path::{Path, PathBuf};
use std::time::{SystemTime, UNIX_EPOCH};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Worktree {
    pub path: PathBuf,
    pub head: String,
    pub branch: Option<String>,
    pub is_main: bool,
    /// Git reports the folder as gone.
    pub is_prunable: bool,
    /// Someone ran `git worktree lock`; git refuses to remove it.
    pub is_locked: bool,
}

/// Where a worktree's branch stands against the repo's main branch.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", tag = "kind")]
pub enum WorkState {
    /// The repo's own folder, or a worktree on the main branch.
    Main,
    /// Every commit is already in the main branch.
    Merged { into: String },
    /// Branch made, nothing committed yet.
    NoCommits,
    /// `ahead` is None when there is no main branch to compare with.
    Unmerged { ahead: Option<u32> },
    Detached,
    /// The folder is gone; git still lists it.
    Missing,
}

/// What else holds the commits of a worktree without a branch of its own.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", tag = "kind", content = "name")]
pub enum CommitHolder { Main(String), Branch(String) }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum WorkCategory { Active, Done, NeedsCheck }

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct WorkItem {
    pub repo: PathBuf,
    pub worktree: Worktree,
    pub state: WorkState,
    /// None when git could not tell, which must never read as "nothing to lose".
    pub uncommitted_files: Option<usize>,
    /// Seconds since 1970.
    pub last_commit: Option<i64>,
    /// Files git ignores, such as .env, that exist nowhere else and would be lost. None when unknown.
    pub local_only_files: Option<Vec<String>>,
    /// A program working inside the folder right now.
    pub running_program: Option<String>,
    /// When its folder was made, in seconds since 1970.
    pub created_at: Option<i64>,
    /// Every uncommitted file was in the main branch exactly like this at some time.
    pub has_only_main_files: bool,
    /// Only for `Detached`. None means that its commits may exist only here.
    pub holder: Option<CommitHolder>,
    /// Only for the project's own folder, while it is on another branch than the main one: where that branch stands.
    pub own_branch: Option<WorkState>,
    /// Programs that wait on a port and work inside the folder.
    pub servers: Vec<RunningServer>,
    /// Only when the user turned on GitHub.
    pub pull_request: Option<PullRequest>,
}

/// Branches that are merged again and again, and still not finished.
const LONG_LIVED: &[&str] = &["main", "master", "trunk", "develop", "development", "dev", "staging"];

const STALE_AFTER: i64 = 30 * 24 * 3600;
const EMPTY_AFTER: i64 = 3 * 24 * 3600;

pub fn now() -> i64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map_or(0, |time| time.as_secs() as i64)
}

impl WorkItem {
    pub fn is_stale(&self, now: i64) -> bool { self.last_commit.is_some_and(|date| now - date > STALE_AFTER) }

    /// Made days ago, and still nothing in it that main does not have.
    pub fn is_left_empty(&self, now: i64) -> bool {
        self.state == WorkState::NoCommits && self.uncommitted_files == Some(0) && self.created_at.is_some_and(|date| now - date > EMPTY_AFTER)
    }

    /// Merged on GitHub in a way git cannot see, such as a squash. The last commit here must be the one GitHub merged.
    pub fn is_merged_on_github(&self) -> bool {
        matches!(self.state, WorkState::Unmerged { .. })
            && self.pull_request.as_ref().is_some_and(|pull| pull.is_in_main && !pull.head.is_empty() && pull.head == self.worktree.head)
    }

    /// Without a branch, but the main version has its commits. Never "done": someone may have just opened it to look at main.
    /// On GitHub it goes by the pull request of the branch that holds the same commits.
    pub fn is_detached_in_main(&self) -> bool {
        self.state == WorkState::Detached && (matches!(self.holder, Some(CommitHolder::Main(_)))
            || self.pull_request.as_ref().is_some_and(|pull| pull.is_in_main && !pull.head.is_empty() && pull.head == self.worktree.head))
    }

    /// The project's own folder, still on a branch that is merged. The name of the main branch it can go back to.
    pub fn branch_to_return_to(&self) -> Option<&str> {
        if !self.worktree.is_main { return None }
        match self.own_branch.as_ref()? {
            WorkState::Merged { into } => Some(into.strip_prefix("origin/").unwrap_or(into)),
            WorkState::Unmerged { .. } => self.pull_request.as_ref()
                .filter(|pull| pull.is_in_main && !pull.head.is_empty() && pull.head == self.worktree.head).map(|pull| pull.base.as_str()),
            _ => None,
        }
    }

    /// The branch whose pull request tells about this work.
    pub fn branch_on_github(&self) -> Option<&String> {
        if let Some(CommitHolder::Branch(name)) = &self.holder { Some(name) } else { self.worktree.branch.as_ref() }
    }

    /// Whether the user may still remove it by hand when it is not finished. Never pre-ticked, always asked.
    pub fn can_be_removed(&self) -> bool {
        !self.worktree.is_main && self.state != WorkState::Missing && !self.worktree.is_locked && self.running_program.is_none()
    }

    /// "Done" means safe to remove: merged with nothing that exists only there, or a folder that is gone.
    pub fn category(&self, now: i64) -> WorkCategory {
        if self.running_program.is_some() { return WorkCategory::Active }
        if matches!(self.state, WorkState::Merged { .. }) || self.is_merged_on_github() {
            let nothing_to_lose = self.uncommitted_files == Some(0) && self.local_only_files.as_ref().is_some_and(Vec::is_empty);
            return if nothing_to_lose && !self.worktree.is_locked { WorkCategory::Done } else { WorkCategory::NeedsCheck };
        }
        match self.state {
            // The drive may only be unplugged: then its root is missing too.
            WorkState::Missing => {
                if self.worktree.is_locked || !has_drive(&self.worktree.path) { WorkCategory::NeedsCheck } else { WorkCategory::Done }
            }
            WorkState::Main => WorkCategory::Active,
            _ => if self.is_stale(now) || self.is_left_empty(now) || self.has_only_main_files || self.is_detached_in_main() { WorkCategory::NeedsCheck } else { WorkCategory::Active },
        }
    }
}

fn has_drive(path: &Path) -> bool {
    if path.starts_with("/Volumes") { return false }
    path.ancestors().last().is_some_and(Path::exists)
}

pub fn parse(porcelain: &str) -> Vec<Worktree> { parse_until(&porcelain.replace("\r\n", "\n"), '\n') }

fn parse_until(text: &str, end: char) -> Vec<Worktree> {
    let gap = format!("{end}{end}");
    let blocks = text.split(&gap).filter_map(|block| {
        let mut tree = Worktree { path: PathBuf::new(), head: String::new(), branch: None, is_main: false, is_prunable: false, is_locked: false };
        for line in block.split(end) {
            let (word, rest) = line.split_once(' ').unwrap_or((line, ""));
            match word {
                "worktree" => tree.path = PathBuf::from(rest),
                "HEAD" => tree.head = rest.into(),
                "branch" => tree.branch = Some(rest.trim_start_matches("refs/heads/").into()),
                "prunable" => tree.is_prunable = true,
                "locked" => tree.is_locked = true,
                _ => {}
            }
        }
        // It goes to git again later, and there anything else could be an option.
        let is_commit = tree.head.is_empty() || [40, 64].contains(&tree.head.len()) && tree.head.bytes().all(|byte| byte.is_ascii_hexdigit());
        (is_commit && !tree.path.as_os_str().is_empty()).then_some(tree)
    });
    // Git lists the repo's own folder first.
    blocks.enumerate().map(|(index, tree)| Worktree { is_main: index == 0, ..tree }).collect()
}

#[derive(Clone, Debug, Default, Serialize)]
pub struct WorkScan { pub repos: Vec<PathBuf>, pub items: Vec<WorkItem> }

/// Finds every repo under the given folders and inspects each of their worktrees.
pub fn scan(roots: &[PathBuf]) -> WorkScan {
    // A chosen folder can sit inside another root.
    let mut repos: Vec<PathBuf> = roots.iter().flat_map(|root| crate::repo_finder::repos(root)).collect();
    repos.sort_by_key(|repo| paths::key(repo));
    repos.dedup_by_key(|repo| paths::key(repo));
    let processes = processes::all().unwrap_or_default();
    // First the worktrees of every project, then all of those together: one project alone can have dozens.
    let found = parallel::each(&repos, parallel::GIT, |repo| { let bases = base_refs(repo); worktrees(repo).into_iter().map(|tree| (repo, bases.clone(), tree)).collect::<Vec<_>>() });
    let found: Vec<_> = found.into_iter().flatten().collect();
    let mut items = parallel::each(&found, parallel::GIT, |(repo, bases, tree)| inspect(tree.clone(), repo, bases, &processes));
    items.sort_by(|a, b| a.worktree.path.cmp(&b.worktree.path));
    let folders: Vec<PathBuf> = items.iter().map(|item| item.worktree.path.clone()).collect();
    let found = servers::scan(&folders);
    for item in &mut items { item.servers = servers::in_folder(&item.worktree.path, &found, &folders) }
    WorkScan { repos, items }
}

/// Only folders that belong to this project. Its list is a file that someone else may have written, and can name any folder on the PC.
fn worktrees(repo: &Path) -> Vec<Worktree> {
    // Ended by a zero, because a path can hold a new line and so look like more than one entry. Git before 2.36 cannot do that.
    let list = git(&["worktree", "list", "--porcelain", "-z"], repo).map(|list| parse_until(&list, '\0'))
        .or_else(|| git(&["worktree", "list", "--porcelain"], repo).map(|list| parse(&list)));
    let mut found = list.unwrap_or_default();
    if found.iter().all(|tree| tree.is_main) { return found }
    // Where the project keeps its notes about each worktree.
    let records = git(&["rev-parse", "--git-common-dir"], repo).and_then(|folder| repo.join(folder.trim()).join("worktrees").canonicalize().ok());
    found.retain(|tree| tree.is_main || !tree.path.exists() || records.as_ref().is_some_and(|records| belongs(&tree.path, records)));
    found
}

/// A worktree has a file named .git that leads back to the project's own note about it.
fn belongs(folder: &Path, records: &Path) -> bool {
    std::fs::read_to_string(folder.join(".git")).ok()
        .and_then(|text| folder.join(text.strip_prefix("gitdir: ")?.trim()).canonicalize().ok())
        .is_some_and(|note| note.parent() == Some(records))
}

/// Every worktree of one repo.
pub fn inspect_repo(repo: &Path, processes: &[RunningProcess]) -> Vec<WorkItem> {
    let bases = base_refs(repo);
    worktrees(repo).into_iter().map(|tree| inspect(tree, repo, &bases, processes)).collect()
}

/// The refs a finished branch ends up in: origin's default branch and its local twin,
/// or main/master when the repo has no origin/HEAD.
pub fn base_refs(repo: &Path) -> Vec<String> {
    let exists = |name: &str| git_succeeds(&["rev-parse", "--verify", "--quiet", &format!("{name}^{{commit}}")], repo);
    let head = git(&["symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD"], repo).unwrap_or_default();
    let head = head.trim();
    // Git would take a name that starts with a dash for an option.
    if !head.is_empty() && !head.starts_with('-') && !head.starts_with("origin/-") {
        return match head.strip_prefix("origin/") {
            Some(local) if exists(local) => vec![head.into(), local.into()],
            _ => vec![head.into()],
        };
    }
    ["origin/main", "origin/master", "main", "master"].into_iter().filter(|name| exists(name)).map(String::from).collect()
}

fn inspect(tree: Worktree, repo: &Path, bases: &[String], processes: &[RunningProcess]) -> WorkItem {
    let exists = tree.path.exists();
    let is_base = |branch: &String| bases.iter().any(|base| base.strip_prefix("origin/").unwrap_or(base) == branch);
    let state = if tree.is_prunable || !exists {
        WorkState::Missing
    } else if tree.is_main || tree.branch.as_ref().is_some_and(is_base) {
        WorkState::Main
    } else if let Some(branch) = &tree.branch {
        branch_state(branch, &tree.head, repo, bases)
    } else {
        WorkState::Detached
    };
    let own_branch = tree.branch.as_ref().filter(|branch| state == WorkState::Main && !is_base(branch) && !LONG_LIVED.contains(&branch.as_str()))
        .map(|branch| branch_state(branch, &tree.head, repo, bases));
    let uncommitted_files = if exists { uncommitted_files(&tree.path) } else { Some(0) };
    let is_in_main = matches!(state, WorkState::Merged { .. } | WorkState::NoCommits);
    WorkItem {
        repo: repo.into(),
        uncommitted_files,
        created_at: std::fs::metadata(&tree.path).and_then(|meta| meta.created()).ok().and_then(|date| Some(date.duration_since(UNIX_EPOCH).ok()?.as_secs() as i64)),
        has_only_main_files: is_in_main && uncommitted_files != Some(0) && has_only_main_files(&tree.path, bases.first()),
        holder: if state == WorkState::Detached { holder(&tree.head, repo, bases) } else { None },
        own_branch,
        servers: vec![],
        last_commit: git(&["log", "-1", "--format=%ct", &tree.head], repo).and_then(|text| text.trim().parse().ok()),
        local_only_files: if exists && !tree.is_main { local_only_files(&tree.path, repo) } else { Some(vec![]) },
        running_program: processes::main_in(&tree.path, processes),
        worktree: tree,
        state,
        pull_request: None,
    }
}

/// The main version or a branch that has this commit, first the one that ends in it.
pub fn holder(head: &str, repo: &Path, bases: &[String]) -> Option<CommitHolder> {
    if head.is_empty() { return None }
    if let Some(base) = bases.iter().find(|base| git_succeeds(&["merge-base", "--is-ancestor", head, base], repo)) { return Some(CommitHolder::Main(base.clone())) }
    ["--points-at", "--contains"].into_iter().find_map(|question| {
        let names = git(&["for-each-ref", "--count=1", "--format=%(refname:lstrip=2)", question, head, "refs/heads"], repo)?;
        let name = names.trim();
        (!name.is_empty()).then(|| CommitHolder::Branch(name.into()))
    })
}

/// True when every uncommitted file was in `base` exactly like this at some time, so git still has it.
/// Anything unusual, such as a deleted file or a link, counts as no.
pub fn has_only_main_files(folder: &Path, base: Option<&String>) -> bool { only_main_files(folder, base).unwrap_or(false) }

fn only_main_files(folder: &Path, base: Option<&String>) -> Option<bool> {
    let status = git_status(&["-z", "--untracked-files=all"], folder)?;
    let entries: Vec<&str> = status.split('\0').filter(|entry| !entry.is_empty()).collect();
    let is_plain = |entry: &&str| {
        let kind = entry.get(..2).is_some_and(|kind| ["??", " M", "M ", "MM", "A ", "AM"].contains(&kind));
        kind && entry.get(3..).and_then(|path| std::fs::symlink_metadata(folder.join(path)).ok()).is_some_and(|meta| meta.is_file() && !paths::is_link(&meta) && !paths::is_cloud(&meta))
    };
    // Windows takes no command of more than 32,767 characters.
    if entries.is_empty() || entries.len() > 300 || status.len() > 20_000 || !entries.iter().all(is_plain) { return None }
    let paths: Vec<&str> = entries.iter().map(|entry| &entry[3..]).collect();
    // As git would store them, because Git for Windows changes line endings. The project's own filters are off.
    let hashes = git(&[&["hash-object", "--"], paths.as_slice()].concat(), folder)?;
    let hashes: Vec<&str> = hashes.lines().collect();
    if hashes.len() != paths.len() { return None }
    let question = ["--literal-pathspecs", "log", "--first-parent", "--diff-merges=first-parent", "--format=", "--raw", "--no-abbrev", "--no-renames", "-z", base?, "--"];
    let log = git(&[&question, paths.as_slice()].concat(), folder)?;
    // ":100644 100644 <old> <new> M" and then the path.
    let words: Vec<&str> = log.split('\0').collect();
    let known: std::collections::HashSet<(&str, &str)> = words.windows(2).filter(|pair| pair[0].starts_with(':'))
        .filter_map(|pair| Some((pair[0].split(' ').nth(3)?, pair[1]))).collect();
    Some(hashes.into_iter().zip(paths).all(|file| known.contains(&file)))
}

fn branch_state(branch: &str, head: &str, repo: &Path, bases: &[String]) -> WorkState {
    let Some(first) = bases.first() else { return WorkState::Unmerged { ahead: None } };
    if let Some(base) = bases.iter().find(|base| git_succeeds(&["merge-base", "--is-ancestor", head, base], repo)) {
        // A branch nobody committed on also sits inside main, so ask the reflog whether commits were
        // made on it. Without a reflog, fall back to "moved past where main is".
        let had_commits = made_commits(branch, repo)
            .unwrap_or_else(|| git(&["rev-parse", base], repo).is_none_or(|main| main.trim() != head));
        return if had_commits { WorkState::Merged { into: base.clone() } } else { WorkState::NoCommits };
    }
    let ahead = git(&["rev-list", "--count", &format!("{first}..{head}")], repo).and_then(|text| text.trim().parse().ok());
    WorkState::Unmerged { ahead }
}

/// Fast-forwards and pulls do not count: they bring in other people's work. None without a reflog.
fn made_commits(branch: &str, repo: &Path) -> Option<bool> {
    let log = git(&["reflog", "show", "--format=%gs", &format!("refs/heads/{branch}"), "--"], repo)?;
    let mut entries = log.lines().filter(|line| !line.is_empty()).peekable();
    entries.peek()?;
    Some(entries.any(|entry| ["commit", "cherry-pick", "rebase", "revert"].iter().any(|word| entry.starts_with(word))))
}

fn uncommitted_files(folder: &Path) -> Option<usize> {
    Some(git_status(&[], folder)?.lines().filter(|line| !line.is_empty()).count())
}

/// Folders and files a build or install brings back.
const REGENERABLE: &[&str] = &[
    "node_modules", ".next", ".nuxt", ".turbo", ".svelte-kit", ".vite", ".parcel-cache", ".cache", ".swc", "dist", "build", "out",
    "coverage", "target", "vendor", "Pods", "DerivedData", ".build", ".gradle", ".venv", "venv", "__pycache__", ".pytest_cache",
    ".mypy_cache", ".ruff_cache", ".eslintcache", ".DS_Store", "Thumbs.db", "desktop.ini", ".vs", "next-env.d.ts",
];

/// `git worktree remove` deletes ignored files without a word, so look for ones worth keeping:
/// not regenerable, and missing from or different in the repo's own folder.
fn local_only_files(folder: &Path, repo: &Path) -> Option<Vec<String>> {
    let list = git(&["ls-files", "--others", "--ignored", "--exclude-standard", "--directory", "-z"], folder)?;
    let is_kept = |path: &&str| {
        let name = path.trim_end_matches('/').rsplit('/').next().unwrap_or(path);
        !REGENERABLE.contains(&name) && !name.ends_with(".log") && !name.ends_with(".tsbuildinfo") && !is_same(&folder.join(path), &repo.join(path))
    };
    Some(list.split('\0').filter(|path| !path.is_empty()).filter(is_kept).map(String::from).collect())
}

/// Same contents, all the way down. Anything unreadable, and any link, counts as different.
fn is_same(a: &Path, b: &Path) -> bool {
    let (Ok(first), Ok(second)) = (std::fs::symlink_metadata(a), std::fs::symlink_metadata(b)) else { return false };
    if [&first, &second].iter().any(|meta| paths::is_link(meta) || paths::is_cloud(meta)) { return false }
    if first.is_dir() != second.is_dir() { return false }
    if !first.is_dir() { return first.len() == second.len() && matches!((std::fs::read(a), std::fs::read(b)), (Ok(x), Ok(y)) if x == y) }
    let names = |folder: &Path| -> Option<Vec<_>> {
        let mut names = std::fs::read_dir(folder).ok()?.map(|entry| entry.map(|entry| entry.file_name())).collect::<Result<Vec<_>, _>>().ok()?;
        names.sort();
        Some(names)
    };
    matches!((names(a), names(b)), (Some(x), Some(y)) if x == y && x.iter().all(|name| is_same(&a.join(name), &b.join(name))))
}
