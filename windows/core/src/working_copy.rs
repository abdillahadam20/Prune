//! One project folder as it is right now: what changed, and how far it is from the server.
//! Changes nothing and never goes online.

use crate::history::{parse_diff, DiffLine};
use crate::shell::{git, git_output, git_status, git_succeeds};
use crate::web_page::WebPage;
use crate::work;
use serde::Serialize;
use std::collections::HashSet;
use std::path::{Path, PathBuf};

/// A file that is not committed yet.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct ChangedFile {
    pub path: String,
    pub kind: ChangedKind,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum ChangedKind {
    Added,
    Changed,
    Deleted,
}

impl ChangedFile {
    /// Such files start unticked, because a pushed password cannot be taken back.
    pub fn may_hold_secrets(&self) -> bool {
        let name = self.path.rsplit('/').next().unwrap_or(&self.path).to_lowercase();
        if [".example", ".sample", ".template", ".pub"].iter().any(|ending| name.ends_with(ending)) {
            return false;
        }
        name == ".env"
            || name.starts_with(".env.")
            || name.starts_with("id_rsa")
            || name.starts_with("id_ed25519")
            || [".pem", ".key", ".p12", ".pfx", ".keystore", ".jks"].iter().any(|ending| name.ends_with(ending))
            || name == "credentials.json"
    }
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct WorkingCopy {
    pub folder: PathBuf,
    /// None when the folder is not on any branch.
    pub branch: Option<String>,
    /// Empty before the first commit.
    pub head: String,
    pub files: Vec<ChangedFile>,
    /// A merge, rebase or the like that was started and not finished.
    pub is_unfinished: bool,
    /// "Name <email>", the way the next commit will be signed. None when git does not know.
    pub author: Option<String>,
    /// Where pushes go. None for a project that exists only on this PC.
    pub remote: Option<String>,
    /// The branch exists on the server, as far as this PC knows.
    pub is_published: bool,
    /// Commits the server does not have.
    pub ahead: usize,
    /// Commits on the server this folder does not have, as of the last time it was asked.
    pub behind: usize,
    /// The branch finished work goes into.
    pub main_branch: Option<String>,
    /// Where a pull request for this branch is opened in the browser.
    pub request_page: Option<String>,
}

pub fn read(folder: &Path) -> Option<WorkingCopy> {
    // Without renames, both halves of one show up as a file each, and each can be ticked.
    let status = git_status(&["-z", "--untracked-files=all", "--no-renames"], folder)?;
    let branch = text(&["symbolic-ref", "--quiet", "--short", "HEAD"], folder);
    let remote = branch.as_deref().and_then(|branch| remote_name(branch, folder));
    let main = work::base_refs(folder).first().map(|name| name.strip_prefix("origin/").unwrap_or(name).to_string());
    let mut copy = WorkingCopy {
        folder: folder.into(),
        branch,
        head: text(&["rev-parse", "--verify", "--quiet", "HEAD"], folder).unwrap_or_default(),
        files: files(&status),
        is_unfinished: is_unfinished(folder),
        author: author(folder),
        remote,
        is_published: false,
        ahead: 0,
        behind: 0,
        main_branch: main,
        request_page: None,
    };
    let (Some(branch), Some(remote)) = (copy.branch.clone(), copy.remote.clone()) else { return Some(copy) };
    if copy.head.is_empty() {
        return Some(copy);
    }
    // Compared with the branch of the same name, because that is where a push goes. The upstream may well be main.
    let twin = format!("refs/remotes/{remote}/{branch}");
    copy.is_published = git_succeeds(&["rev-parse", "--verify", "--quiet", &twin], folder);
    let twin_up_to = format!("^{twin}");
    let elsewhere = format!("--remotes={remote}");
    copy.ahead = if copy.is_published {
        count(&["HEAD", &twin_up_to], folder)
    } else {
        count(&["HEAD", "--not", &elsewhere], folder)
    };
    copy.behind = if copy.is_published { count(&[twin.as_str(), "^HEAD"], folder) } else { 0 };
    if let Some(main) = &copy.main_branch {
        if *main != branch {
            if let Some(address) = text(&["remote", "get-url", &remote], folder) {
                copy.request_page = WebPage::new(&address).map(|page| page.new_request(&branch, main));
            }
        }
    }
    Some(copy)
}

/// What a commit of this file would record: the file on disk against the last commit. None when it is too big to draw.
pub fn diff(file: &ChangedFile, folder: &Path) -> Option<Vec<DiffLine>> {
    let size = std::fs::metadata(folder.join(&file.path)).map_or(0, |meta| meta.len());
    if size >= 2_000_000 {
        return None;
    }
    let options = ["-c", "color.ui=false", "--literal-pathspecs", "diff", "--no-ext-diff", "--no-textconv", "--no-renames", "--ignore-submodules=dirty"];
    let mut arguments = options.to_vec();
    arguments.extend(["HEAD", "--", file.path.as_str()]);
    let tracked = git_output(&arguments, folder).unwrap_or_default();
    if !tracked.is_empty() {
        return Some(parse_diff(&tracked));
    }
    // Git does not know the file yet, so hold it against nothing. "Different" is exit status 1 here.
    let mut arguments = options.to_vec();
    arguments.extend(["--no-index", "--", "/dev/null", file.path.as_str()]);
    Some(parse_diff(&git_output(&arguments, folder).unwrap_or_default()))
}

fn files(status: &str) -> Vec<ChangedFile> {
    let mut seen: HashSet<String> = HashSet::new();
    // A path that ends in a slash is another git project inside this one, which must not be committed.
    parse_status(status).into_iter().filter(|file| !file.path.ends_with('/') && seen.insert(file.path.clone())).collect()
}

/// Reads `git status --porcelain -z`: "XY path", and after a rename also the old path.
pub fn parse_status(status: &str) -> Vec<ChangedFile> {
    let mut files = vec![];
    let mut entries = status.split('\0').filter(|entry| !entry.is_empty());
    while let Some(entry) = entries.next() {
        if entry.chars().count() <= 3 {
            continue;
        }
        let code: String = entry.chars().take(2).collect();
        if code.contains('R') || code.contains('C') {
            let _ = entries.next();
        }
        let kind = if code == "??" || code.contains('A') {
            ChangedKind::Added
        } else if code.contains('D') {
            ChangedKind::Deleted
        } else {
            ChangedKind::Changed
        };
        files.push(ChangedFile { path: entry.chars().skip(3).collect(), kind });
    }
    files
}

/// The branch's own server, or "origin", or the only one there is.
fn remote_name(branch: &str, folder: &Path) -> Option<String> {
    let all: Vec<String> = text(&["remote"], folder).map(|remotes| remotes.lines().map(String::from).collect()).unwrap_or_default();
    if let Some(own) = text(&["config", "--get", &format!("branch.{branch}.remote")], folder) {
        if all.contains(&own) {
            return Some(own);
        }
    }
    if all.iter().any(|name| name == "origin") {
        Some("origin".into())
    } else if all.len() == 1 {
        Some(all[0].clone())
    } else {
        None
    }
}

fn is_unfinished(folder: &Path) -> bool {
    ["MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "rebase-merge", "rebase-apply"].iter().any(|name| {
        text(&["rev-parse", "--git-path", name], folder).is_some_and(|path| folder.join(path).exists())
    })
}

fn author(folder: &Path) -> Option<String> {
    // "Name <email> 1700000000 +0700"
    let line = text(&["-c", "user.useConfigOnly=true", "var", "GIT_AUTHOR_IDENT"], folder)?;
    let end = line.rfind('>')?;
    Some(line[..=end].to_string())
}

fn count(range: &[&str], folder: &Path) -> usize {
    let mut arguments = vec!["rev-list", "--count"];
    arguments.extend_from_slice(range);
    arguments.push("--");
    git(&arguments, folder).and_then(|text| text.trim().parse().ok()).unwrap_or(0)
}

fn text(arguments: &[&str], folder: &Path) -> Option<String> {
    let output = git(arguments, folder)?.trim().to_string();
    (!output.is_empty()).then_some(output)
}
