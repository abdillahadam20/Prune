//! A project's commits, read from the copy on this PC. It never fetches, so GitHub and GitLab
//! projects work alike.

use crate::shell::{git_succeeds, git_with};
use crate::web_page::WebPage;
use serde::Serialize;
use std::path::Path;

/// Bigger changes are not worth drawing line by line.
pub const LARGEST_DIFF: usize = 20_000;

/// The user's own diff tools and colours would garble the output.
const SETTINGS: &[&str] = &["-c", "color.ui=false", "-c", "log.showSignature=false", "-c", "core.quotePath=false"];

/// One line of a project's history.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Commit {
    pub hash: String,
    pub parents: Vec<String>,
    pub author: String,
    /// Seconds since 1970.
    pub date: i64,
    pub subject: String,
    /// Branches and tags that point here.
    pub refs: Vec<CommitRef>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CommitRef {
    pub name: String,
    pub kind: RefKind,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum RefKind {
    Branch,
    Remote,
    Tag,
}

/// One commit in full, read when the user clicks it.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CommitDetails {
    pub hash: String,
    pub author: String,
    /// Seconds since 1970.
    pub date: i64,
    pub subject: String,
    /// The message below its first line.
    pub body: String,
    pub is_merge: bool,
    /// For a merge: what it brought into the branch.
    pub files: Vec<CommitFile>,
    /// Its page on GitHub or GitLab. None when it was never pushed.
    pub page: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct CommitFile {
    pub path: String,
    /// Set when the file was renamed.
    pub old_path: Option<String>,
    /// None for files that are not text.
    pub added: Option<u32>,
    pub removed: Option<u32>,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct DiffLine {
    pub kind: DiffKind,
    pub text: String,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum DiffKind {
    Added,
    Removed,
    Same,
    Gap,
}

fn git(arguments: &[&str], repo: &Path) -> Option<String> {
    let mut all = SETTINGS.to_vec();
    all.extend_from_slice(arguments);
    // A partial clone would download what is missing.
    git_with(&all, repo, &[("GIT_NO_LAZY_FETCH", "1")])
}

/// Every branch, newest first. None when git cannot read the project.
pub fn commits(repo: &Path, limit: usize) -> Option<Vec<Commit>> {
    let format = "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%D%x1f%s";
    let max = format!("--max-count={limit}");
    let mut arguments = vec!["log", "--date-order", "--decorate=full", &max, format, "--branches", "--remotes", "--tags"];
    // A new project has no HEAD yet, and asking for it would fail.
    if git_succeeds(&["rev-parse", "--verify", "--quiet", "HEAD"], repo) {
        arguments.push("HEAD");
    }
    arguments.push("--");
    git(&arguments, repo).map(|log| parse_log(&log))
}

pub fn parse_log(log: &str) -> Vec<Commit> {
    log.lines().filter_map(|line| {
        let parts: Vec<&str> = line.splitn(6, '\u{1f}').collect();
        if parts.len() != 6 {
            return None;
        }
        Some(Commit {
            hash: parts[0].into(),
            parents: parts[1].split(' ').filter(|parent| !parent.is_empty()).map(String::from).collect(),
            author: parts[3].into(),
            date: parts[2].parse().ok()?,
            subject: parts[5].into(),
            refs: parts[4].split(", ").filter_map(commit_ref).collect(),
        })
    })
    .collect()
}

fn commit_ref(text: &str) -> Option<CommitRef> {
    let name = text.replace("HEAD -> ", "").replace("tag: ", "");
    let (name, kind) = if let Some(name) = name.strip_prefix("refs/heads/") {
        (name, RefKind::Branch)
    } else if let Some(name) = name.strip_prefix("refs/tags/") {
        (name, RefKind::Tag)
    } else {
        let name = name.strip_prefix("refs/remotes/")?;
        if name.ends_with("/HEAD") {
            return None;
        }
        (name, RefKind::Remote)
    };
    Some(CommitRef { name: name.into(), kind })
}

pub fn details(hash: &str, repo: &Path) -> Option<CommitDetails> {
    let text = git(&["show", "-s", "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%s%x1f%b", hash, "--"], repo)?;
    let parts: Vec<&str> = text.splitn(6, '\u{1f}').collect();
    if parts.len() != 6 {
        return None;
    }
    let files = git(&["show", "--first-parent", "--format=", "--numstat", "-z", "-M", "--no-ext-diff", "--no-textconv", hash, "--"], repo)
        .unwrap_or_default();
    Some(CommitDetails {
        hash: parts[0].into(),
        author: parts[3].into(),
        date: parts[2].parse().ok()?,
        subject: parts[4].into(),
        body: parts[5].trim().to_string(),
        is_merge: parts[1].contains(' '),
        files: parse_numstat(&files),
        page: commit_page(hash, repo),
    })
}

/// "added TAB removed TAB path", or for a rename an empty path followed by the old and the new one.
pub fn parse_numstat(numstat: &str) -> Vec<CommitFile> {
    let mut files = vec![];
    let mut entries = numstat.split('\0').filter(|entry| !entry.is_empty());
    while let Some(entry) = entries.next() {
        let parts: Vec<&str> = entry.splitn(3, '\t').collect();
        if parts.len() != 3 {
            continue;
        }
        let mut file = CommitFile { path: parts[2].into(), old_path: None, added: parts[0].trim().parse().ok(), removed: parts[1].parse().ok() };
        if file.path.is_empty() {
            let (Some(old), Some(new)) = (entries.next(), entries.next()) else { break };
            file.path = new.into();
            file.old_path = Some(old.into());
        }
        files.push(file);
    }
    files
}

/// What changed in one file. Empty when there is nothing to show as text.
pub fn diff(file: &CommitFile, commit: &str, repo: &Path) -> Option<Vec<DiffLine>> {
    // Literal, because a name such as "[id].tsx" would otherwise be read as a pattern.
    let paths: Vec<String> = file.old_path.iter().chain(std::iter::once(&file.path)).map(|path| format!(":(top,literal){path}")).collect();
    let mut arguments = vec!["show", "--first-parent", "--format=", "--patch", "-M", "--no-ext-diff", "--no-textconv", commit, "--"];
    arguments.extend(paths.iter().map(String::as_str));
    git(&arguments, repo).map(|text| parse_diff(&text))
}

pub fn parse_diff(diff: &str) -> Vec<DiffLine> {
    // Everything before the first "@@" names the file again.
    let mut result: Vec<DiffLine> = diff
        .lines()
        .skip_while(|line| !line.starts_with("@@"))
        .filter_map(|line| {
            let kind = match line.chars().next()? {
                '+' => DiffKind::Added,
                '-' => DiffKind::Removed,
                ' ' => DiffKind::Same,
                '@' => DiffKind::Gap,
                _ => return None,
            };
            let text = if kind == DiffKind::Gap { String::new() } else { line.chars().skip(1).collect() };
            Some(DiffLine { kind, text })
        })
        .collect();
    if result.first().is_some_and(|line| line.kind == DiffKind::Gap) {
        result.remove(0);
    }
    result
}

/// Its page on the web.
fn commit_page(hash: &str, repo: &Path) -> Option<String> {
    let remote = git(&["remote", "get-url", "origin"], repo)?;
    let remote = remote.trim();
    let known = git(&["for-each-ref", "--count=1", "--contains", hash, "refs/remotes/origin"], repo)?;
    if known.is_empty() {
        return None;
    }
    Some(WebPage::new(remote)?.commit(hash))
}

/// Which lane each commit sits in, and the lines that join it to its neighbours.
pub mod commit_graph {
    use serde::Serialize;

    #[derive(Clone, Debug, PartialEq, Eq, Serialize)]
    #[serde(rename_all = "camelCase")]
    pub struct Row {
        /// The commit's own lane.
        pub lane: usize,
        /// Lanes that come in from above and end at this commit.
        pub incoming: Vec<usize>,
        /// Lanes that pass by.
        pub passing: Vec<usize>,
        /// Lanes that leave downwards, one for each parent.
        pub outgoing: Vec<usize>,
    }

    /// Commits must come newest first, children before parents.
    pub fn rows(commits: &[(String, Vec<String>)]) -> Vec<Row> {
        // The commit each lane is on its way to.
        let mut lanes: Vec<Option<String>> = vec![];
        let mut rows = Vec::with_capacity(commits.len());
        for (hash, parents) in commits {
            let incoming: Vec<usize> =
                lanes.iter().enumerate().filter(|(_, lane)| lane.as_deref() == Some(hash.as_str())).map(|(index, _)| index).collect();
            let passing: Vec<usize> = lanes
                .iter()
                .enumerate()
                .filter(|(_, lane)| lane.is_some() && lane.as_deref() != Some(hash.as_str()))
                .map(|(index, _)| index)
                .collect();
            let lane = incoming.first().copied().unwrap_or_else(|| free(&mut lanes));
            for index in &incoming {
                lanes[*index] = None;
            }
            let mut outgoing = vec![];
            for (index, parent) in parents.iter().enumerate() {
                if index == 0 {
                    lanes[lane] = Some(parent.clone());
                    outgoing.push(lane);
                } else {
                    let found = lanes.iter().position(|slot| slot.as_deref() == Some(parent.as_str()));
                    let target = found.unwrap_or_else(|| free(&mut lanes));
                    lanes[target] = Some(parent.clone());
                    outgoing.push(target);
                }
            }
            rows.push(Row { lane, incoming, passing, outgoing });
        }
        rows
    }

    fn free(lanes: &mut Vec<Option<String>>) -> usize {
        if let Some(gap) = lanes.iter().position(Option::is_none) {
            return gap;
        }
        lanes.push(None);
        lanes.len() - 1
    }
}
