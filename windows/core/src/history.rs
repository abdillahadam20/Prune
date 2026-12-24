//! A project's commits, read from the copy on this PC. It never fetches, so GitHub and GitLab
//! projects work alike.

use crate::branches::{self, Branch};
use crate::shell::{git_succeeds, git_with};
use crate::web_page::WebPage;
use crate::work::base_refs;
use serde::Serialize;
use std::collections::{HashMap, HashSet};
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
    /// Files it changed. Only read when one branch is shown; a merge has none.
    pub file_count: Option<u32>,
}

/// A branch held against the project's main one.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BranchLine {
    #[serde(flatten)]
    pub branch: Branch,
    /// Its newest commit.
    pub tip: String,
    /// Commits the main branch does not have. Zero for a branch that was merged, and for a new one.
    pub ahead: usize,
    pub is_main: bool,
}

/// The commits of one branch, newest first, and where it left the main one.
#[derive(Clone, Debug, PartialEq)]
pub struct BranchCommits {
    pub own: Vec<Commit>,
    pub start: Option<Commit>,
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
    /// The branches it is on. Only the main one when that has it, because then nearly every branch does.
    pub branches: Vec<String>,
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

const LINE: &str = "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%D%x1f%s";

/// Every branch, newest first. None when git cannot read the project.
pub fn commits(repo: &Path, limit: usize) -> Option<Vec<Commit>> {
    let max = format!("--max-count={limit}");
    let mut arguments = vec!["log", "--date-order", "--decorate=full", &max, LINE, "--branches", "--remotes", "--tags"];
    // A new project has no HEAD yet, and asking for it would fail.
    if git_succeeds(&["rev-parse", "--verify", "--quiet", "HEAD"], repo) {
        arguments.push("HEAD");
    }
    arguments.push("--");
    git(&arguments, repo).map(|log| parse_log(&log))
}

pub fn parse_log(log: &str) -> Vec<Commit> {
    let mut commits: Vec<Commit> = vec![];
    for line in log.lines() {
        // " 3 files changed, 48 insertions(+)" belongs to the commit above it.
        if line.starts_with(' ') {
            if let Some(last) = commits.last_mut() {
                last.file_count = line.split_whitespace().next().and_then(|count| count.parse().ok());
            }
            continue;
        }
        let parts: Vec<&str> = line.splitn(6, '\u{1f}').collect();
        let (6, Some(Ok(date))) = (parts.len(), parts.get(2).map(|date| date.parse())) else { continue };
        commits.push(Commit {
            hash: parts[0].into(),
            parents: parts[1].split(' ').filter(|parent| !parent.is_empty()).map(String::from).collect(),
            author: parts[3].into(),
            date,
            subject: parts[5].into(),
            refs: parts[4].split(", ").filter_map(commit_ref).collect(),
            file_count: None,
        });
    }
    commits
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

/// Every branch with the number of commits the main one does not have. None when git cannot read the project.
pub fn lines(repo: &Path) -> Option<Vec<BranchLine>> {
    let branches = branches::branches(repo)?;
    let refs = git(&["for-each-ref", "--format=%(objectname) %(refname)", "refs/heads", "refs/remotes"], repo)?;
    let tips: HashMap<&str, &str> = refs.lines().filter_map(|line| line.split_once(' ')).map(|(tip, name)| (name, tip)).collect();
    let bases = base_refs(repo);
    let mains: HashSet<&str> = bases.iter().map(|base| base.strip_prefix("origin/").unwrap_or(base)).collect();
    // One trip for all branches: asking git per branch takes seconds in a project with hundreds.
    let outside = if bases.is_empty() {
        String::new()
    } else {
        let mut arguments = vec!["rev-list", "--parents", "--branches", "--remotes", "--not"];
        arguments.extend(bases.iter().map(String::as_str));
        arguments.push("--");
        git(&arguments, repo).unwrap_or_default()
    };
    let ahead = commits_behind(&tips.values().copied().collect(), &outside);
    let lines = branches.into_iter().filter_map(|branch| {
        let name = match &branch.remote {
            Some(remote) => format!("refs/remotes/{remote}/{}", branch.name),
            None => format!("refs/heads/{}", branch.name),
        };
        let tip = *tips.get(name.as_str())?;
        let is_main = mains.contains(branch.name.as_str());
        Some(BranchLine { branch, tip: tip.into(), ahead: ahead.get(tip).copied().unwrap_or(0), is_main })
    });
    Some(lines.collect())
}

/// How many of the listed commits each tip leads to.
fn commits_behind<'a>(tips: &HashSet<&'a str>, parents: &str) -> HashMap<&'a str, usize> {
    let rows: Vec<Vec<&str>> = parents.lines().map(|line| line.split(' ').collect()).collect();
    let number: HashMap<&str, usize> = rows.iter().enumerate().map(|(index, row)| (row[0], index)).collect();
    let links: Vec<Vec<usize>> = rows.iter().map(|row| row[1..].iter().filter_map(|parent| number.get(parent).copied()).collect()).collect();
    let mut seen_by = vec![usize::MAX; rows.len()];
    let mut result = HashMap::new();
    for (turn, tip) in tips.iter().enumerate() {
        let Some(&start) = number.get(tip) else { continue };
        let (mut waiting, mut count) = (vec![start], 0);
        seen_by[start] = turn;
        while let Some(next) = waiting.pop() {
            count += 1;
            for &parent in &links[next] {
                if seen_by[parent] != turn {
                    seen_by[parent] = turn;
                    waiting.push(parent);
                }
            }
        }
        result.insert(*tip, count);
    }
    result
}

/// The commits behind `tip`. With `is_own` only those the main branch lacks, and where they left it;
/// otherwise the line the branch is on, with each merge as one entry.
pub fn branch_commits(tip: &str, is_own: bool, repo: &Path, limit: usize) -> Option<BranchCommits> {
    let max = format!("--max-count={limit}");
    let options = ["--topo-order", "--decorate=full", &max, LINE];
    if !is_own {
        let log = git(&[&["log", "--first-parent"], &options[..], &[tip, "--"]].concat(), repo)?;
        return Some(BranchCommits { own: parse_log(&log), start: None });
    }
    let bases = base_refs(repo);
    let bases: Vec<&str> = bases.iter().map(String::as_str).collect();
    let range = [&[tip, "--not"], &bases[..], &["--"]].concat();
    // A partial clone lacks the files to count, and the commits are still worth showing.
    let log = git(&[&["log", "--shortstat"], &options[..], &range[..]].concat(), repo)
        .or_else(|| git(&[&["log"], &options[..], &range[..]].concat(), repo))?;
    let start = git(&[&["merge-base", tip], &bases[..]].concat(), repo)
        .and_then(|base| git(&["log", "--decorate=full", "--max-count=1", LINE, base.trim(), "--"], repo))
        .and_then(|log| parse_log(&log).into_iter().next());
    Some(BranchCommits { own: parse_log(&log), start })
}

/// Commits that no server has, as far as this PC knows. Empty for a project without one.
pub fn unpushed(repo: &Path) -> HashSet<String> {
    if git(&["remote"], repo).is_none_or(|remotes| remotes.trim().is_empty()) {
        return HashSet::new();
    }
    let list = git(&["rev-list", "--branches", "--not", "--remotes", "--"], repo).unwrap_or_default();
    list.lines().map(String::from).collect()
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
        branches: branches_with(parts[0], repo),
    })
}

fn branches_with(hash: &str, repo: &Path) -> Vec<String> {
    let list = git(&["for-each-ref", "--contains", hash, "--format=%(refname)", "refs/heads", "refs/remotes"], repo).unwrap_or_default();
    let mut names: Vec<String> = vec![];
    for line in list.lines().filter(|line| !line.ends_with("/HEAD")) {
        let name = line.strip_prefix("refs/heads/").or_else(|| line.strip_prefix("refs/remotes/")?.split_once('/').map(|(_, name)| name));
        if let Some(name) = name.filter(|name| !names.iter().any(|known| known == name)) {
            names.push(name.into());
        }
    }
    let bases = base_refs(repo);
    match names.iter().position(|name| bases.iter().any(|base| base.strip_prefix("origin/").unwrap_or(base) == name)) {
        Some(main) => vec![names.swap_remove(main)],
        None => names,
    }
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
