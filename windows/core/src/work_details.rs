//! What is going on inside one task's folder, read when the user opens it. Only reads.

use crate::local_files::{self, LocalFile};
use crate::paths;
use crate::processes;
use crate::shell::{git, git_status};
use crate::work::{self, WorkItem, WorkState};
use crate::working_copy::{parse_status, ChangedFile};
use serde::Serialize;
use std::collections::{BTreeSet, HashSet};
use std::path::Path;
use std::time::UNIX_EPOCH;

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Commit {
    pub hash: String,
    /// Seconds since 1970.
    pub date: i64,
    pub subject: String,
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct WorkDetails {
    /// Commits made for this task, newest first.
    pub commits: Vec<Commit>,
    /// Not committed yet. None when git could not tell.
    pub files: Option<Vec<ChangedFile>>,
    /// Ignored by git and only in this folder.
    pub local_files: Vec<LocalFile>,
    pub programs: Vec<String>,
    pub created_at: Option<i64>,
}

pub fn details(item: &WorkItem) -> WorkDetails {
    let folder = &item.worktree.path;
    let exists = folder.exists();
    let files = if exists {
        git_status(&["-z"], folder).map(|status| parse_status(&status))
    } else {
        Some(vec![])
    };
    let (programs, created_at) = if exists { (programs(folder), created(folder)) } else { (vec![], None) };
    let local_files = item.local_only_files.iter().flatten()
        .map(|path| LocalFile { path: path.clone(), kind: local_files::kind(path, folder) })
        .collect();
    WorkDetails { commits: commits(item), files, local_files, programs, created_at }
}

fn commits(item: &WorkItem) -> Vec<Commit> {
    let head = &item.worktree.head;
    if head.is_empty() {
        return vec![];
    }
    let format = "--format=%H%x1f%ct%x1f%s";
    let repo = &item.repo;
    match &item.state {
        WorkState::NoCommits => vec![],
        WorkState::Main => parse(&git(&["log", format, "--max-count=10", head], repo).unwrap_or_default()),
        WorkState::Unmerged { .. } | WorkState::Detached => {
            let Some(base) = work::base_refs(repo).first().cloned() else { return vec![] };
            let range = format!("{base}..{head}");
            parse(&git(&["log", format, "--max-count=200", &range], repo).unwrap_or_default())
        }
        // Main already holds these, so the branch's own history tells which ones were made here.
        WorkState::Merged { .. } | WorkState::Missing => {
            let Some(branch) = &item.worktree.branch else { return vec![] };
            let reference = format!("refs/heads/{branch}");
            let Some(reflog) = git(&["reflog", "show", "--format=%H%x1f%gs", &reference, "--"], repo) else { return vec![] };
            let mut own = HashSet::new();
            for line in reflog.lines() {
                if let Some((hash, action)) = line.split_once('\x1f') {
                    if is_own_work(action) {
                        own.insert(hash.to_string());
                    }
                }
            }
            let log = git(&["log", format, "--max-count=200", head], repo).unwrap_or_default();
            parse(&log).into_iter().filter(|commit| own.contains(&commit.hash)).collect()
        }
    }
}

/// Fast-forwards and pulls do not count: they bring in other people's work.
fn is_own_work(reflog_entry: &str) -> bool {
    ["commit", "cherry-pick", "rebase", "revert"].iter().any(|word| reflog_entry.starts_with(word))
}

fn parse(log: &str) -> Vec<Commit> {
    log.lines().filter_map(|line| {
        let mut parts = line.splitn(3, '\x1f');
        let hash = parts.next()?.to_string();
        let date = parts.next()?.parse().ok()?;
        let subject = parts.next()?.to_string();
        Some(Commit { hash, date, subject })
    }).collect()
}

/// Every program inside `folder`, without shells when something else runs too.
fn programs(folder: &Path) -> Vec<String> {
    let Some(all) = processes::all() else { return vec![] };
    let folder = paths::real(folder);
    let inside: BTreeSet<String> = all.iter()
        .filter(|process| process.folder.as_ref().is_some_and(|place| paths::is_inside(place, &folder)))
        .map(|process| process.name.clone())
        .collect();
    let telling: Vec<String> = inside.iter().filter(|name| !processes::is_shell(name)).cloned().collect();
    if telling.is_empty() { inside.into_iter().collect() } else { telling }
}

fn created(folder: &Path) -> Option<i64> {
    let time = std::fs::metadata(folder).ok()?.created().ok()?;
    Some(time.duration_since(UNIX_EPOCH).ok()?.as_secs() as i64)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::work::inspect_repo;
    use crate::working_copy::ChangedKind;
    use std::path::{Path, PathBuf};
    use std::process::Command;
    use std::sync::atomic::{AtomicU32, Ordering};

    struct Sandbox(PathBuf);

    impl Sandbox {
        fn new() -> Sandbox {
            static NEXT: AtomicU32 = AtomicU32::new(0);
            let root = std::env::temp_dir().join(format!("prune-details-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
            std::fs::create_dir_all(&root).unwrap();
            Sandbox(root)
        }

        fn write(&self, path: &str, text: &str) {
            let path = self.0.join(path);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, text).unwrap();
        }

        fn git(&self, folder: &str, arguments: &[&str]) {
            let output = Command::new("git")
                .args(["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.autocrlf=false", "-c", "gc.auto=0"])
                .args(arguments)
                .current_dir(self.0.join(folder))
                .output()
                .unwrap();
            assert!(output.status.success(), "{arguments:?}: {}", String::from_utf8_lossy(&output.stderr));
        }

        fn commit(&self, folder: &str, file: &str) {
            self.write(&format!("{folder}/{file}"), file);
            self.git(folder, &["add", "."]);
            self.git(folder, &["commit", "-qm", file]);
        }
    }

    impl Drop for Sandbox {
        fn drop(&mut self) { let _ = std::fs::remove_dir_all(&self.0); }
    }

    fn only_task(root: &Path, repo: &str) -> WorkItem {
        inspect_repo(&root.join(repo), &[]).into_iter().find(|item| !item.worktree.is_main).unwrap()
    }

    #[test]
    fn reads_what_a_task_changed() {
        let box_ = Sandbox::new();
        std::fs::create_dir_all(box_.0.join("app")).unwrap();
        box_.git("app", &["init", "-q", "-b", "main"]);
        box_.commit("app", "readme");
        box_.git("app", &["worktree", "add", "-q", "-b", "feat/a", box_.0.join("a").to_str().unwrap()]);
        box_.commit("a", "one");
        box_.commit("a", "two");
        box_.write("a/new file.txt", "x");
        std::fs::remove_file(box_.0.join("a/one")).unwrap();

        let found = details(&only_task(&box_.0, "app"));
        assert_eq!(found.commits.len(), 2);
        let files = found.files.as_ref().unwrap();
        let paths: HashSet<&str> = files.iter().map(|file| file.path.as_str()).collect();
        assert_eq!(paths, HashSet::from(["new file.txt", "one"]));
        assert_eq!(files.iter().find(|file| file.path == "one").unwrap().kind, ChangedKind::Deleted);
        assert!(found.created_at.is_some());

        // Merged work still shows its own commits, and none of main's.
        box_.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "feat/a"]);
        assert_eq!(details(&only_task(&box_.0, "app")).commits.len(), 2);
    }

    #[test]
    fn reads_renames_in_status() {
        let files = parse_status("R  new.swift\0old.swift\0 M b.swift\0?? c d.txt\0");
        let paths: Vec<&str> = files.iter().map(|file| file.path.as_str()).collect();
        assert_eq!(paths, ["new.swift", "b.swift", "c d.txt"]);
        let kinds: Vec<ChangedKind> = files.iter().map(|file| file.kind).collect();
        assert_eq!(kinds, [ChangedKind::Changed, ChangedKind::Changed, ChangedKind::Added]);
    }
}
