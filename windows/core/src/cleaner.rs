//! Everything here deletes, for good unless it says otherwise. Call it only from the plan, after the user confirmed.

use crate::caches::{Cache, Places};
use crate::folder_size::FolderSize;
use crate::shell::{git, git_succeeds};
use crate::work::{inspect_repo, now, WorkCategory, WorkItem, WorkState};
use crate::{paths, processes, uninstaller};
use serde::Serialize;
use std::path::{Path, PathBuf};
use std::time::Duration;

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", tag = "kind")]
pub enum Outcome {
    Done { freed: i64, note: Option<Note> },
    /// The situation changed since the scan, so nothing was touched.
    Skipped { reason: Reason },
    Failed { reason: Reason },
}

/// What was kept on purpose, or could not be removed, although the rest worked.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", tag = "kind")]
pub enum Note { BranchKept, EntriesKept { count: usize }, LeftoversMoved { count: usize }, LeftoversKept { count: usize } }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Reason {
    AlreadyGone, ProgramsUnknown, ChangedSinceScan, InUseOrEmpty, FilesOpen, GitRefused, NotPermitted,
    AlreadyClosed, OffLimits, ProgramRunning, NotResponding, StillOpen, StillRunning, NotRemoved, NotStarted,
}

/// Looks at the worktree again first: the scan the user saw may be minutes old.
pub fn remove_worktree(item: &WorkItem) -> Outcome {
    let path = &item.worktree.path;
    let Some(processes) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let found = inspect_repo(&item.repo, &processes).into_iter().find(|now| paths::key(&now.worktree.path) == paths::key(path));
    let Some(current) = found else { return Outcome::Skipped { reason: Reason::AlreadyGone } };
    let is_same = current.state == item.state && current.worktree.head == item.worktree.head && current.worktree.branch == item.worktree.branch;
    if current.worktree.is_main || current.category(now()) != WorkCategory::Done || !is_same {
        return Outcome::Skipped { reason: Reason::ChangedSinceScan };
    }
    // Windows keeps open files, so git would delete half of the folder and then stop.
    if path.exists() && !is_free(path) { return Outcome::Skipped { reason: Reason::FilesOpen } }

    let freed = FolderSize::measure(path).freeable();
    // Never --force: git itself refuses when something is unsaved or locked.
    if git(&["worktree", "remove", "--", &path.to_string_lossy()], &item.repo).is_none() {
        return Outcome::Failed { reason: Reason::GitRefused };
    }
    let (WorkState::Merged { .. }, Some(branch)) = (&current.state, &current.worktree.branch) else { return Outcome::Done { freed, note: None } };
    // -d, not -D: git keeps the branch when it is not sure everything is merged.
    let is_deleted = git_succeeds(&["branch", "-d", "--", branch], &item.repo);
    Outcome::Done { freed, note: (!is_deleted).then_some(Note::BranchKept) }
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Way { RecycleBin, Permanent }

/// Removes a task that is not finished, because the user picked it by hand. Its branch always stays.
pub fn remove_open_task(item: &WorkItem, way: Way) -> Outcome {
    let path = &item.worktree.path;
    let Some(processes) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let found = inspect_repo(&item.repo, &processes).into_iter().find(|now| paths::key(&now.worktree.path) == paths::key(path));
    let Some(current) = found.filter(|now| now.state != WorkState::Missing) else { return Outcome::Skipped { reason: Reason::AlreadyGone } };
    if current.running_program.is_some() { return Outcome::Skipped { reason: Reason::StillRunning } }
    if !current.can_be_removed() { return Outcome::Skipped { reason: Reason::OffLimits } }
    // The question named what would be lost, so nothing may have been added since.
    let is_same = current.worktree.head == item.worktree.head && current.worktree.branch == item.worktree.branch
        && current.uncommitted_files == item.uncommitted_files && current.local_only_files == item.local_only_files;
    if !is_same { return Outcome::Skipped { reason: Reason::ChangedSinceScan } }
    if !is_free(path) { return Outcome::Skipped { reason: Reason::FilesOpen } }

    let before = FolderSize::measure(path).freeable();
    let is_removed = match way {
        Way::RecycleBin => uninstaller::recycle(path),
        Way::Permanent => std::fs::remove_dir_all(path).is_ok(),
    };
    if !is_removed {
        let freed = (before - FolderSize::measure(path).freeable()).max(0);
        return if freed == 0 { Outcome::Failed { reason: Reason::NotPermitted } } else { Outcome::Done { freed, note: Some(Note::LeftoversKept { count: 1 }) } };
    }
    // In the Recycle Bin git's record stays, so putting the folder back makes it work again.
    if way == Way::Permanent { git(&["worktree", "remove", "--", &path.to_string_lossy()], &item.repo); }
    Outcome::Done { freed: before, note: current.worktree.branch.is_some().then_some(Note::BranchKept) }
}

pub fn clean(cache: &'static Cache, places: &Places) -> Outcome {
    let Some(processes) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let contents = cache.contents(places, &processes);
    if contents.is_empty() { return Outcome::Skipped { reason: Reason::InUseOrEmpty } }
    let (mut freed, mut kept) = (0, 0);
    for path in contents {
        let before = FolderSize::measure(&path).freeable();
        // Moved aside first: that fails as a whole when a file in it is open, instead of halfway.
        let Some(aside) = free_name(&path) else { kept += 1; continue };
        if std::fs::rename(&path, &aside).is_err() { kept += 1; continue }
        let is_removed = if aside.is_dir() { std::fs::remove_dir_all(&aside) } else { std::fs::remove_file(&aside) }.is_ok();
        if is_removed { freed += before } else {
            kept += 1;
            freed += (before - FolderSize::measure(&aside).freeable()).max(0);
        }
    }
    if freed == 0 && kept > 0 { return Outcome::Failed { reason: Reason::NotPermitted } }
    Outcome::Done { freed, note: (kept > 0).then_some(Note::EntriesKept { count: kept }) }
}

/// True when nothing in the folder is open. Windows refuses to rename a folder with an open file in it,
/// or one a program works in, so a rename there and back asks exactly that and changes nothing.
fn is_free(folder: &Path) -> bool {
    let Some(aside) = free_name(folder) else { return false };
    if std::fs::rename(folder, &aside).is_err() { return false }
    // A virus scanner may look in for a moment. The folder must get its name back.
    for _ in 0..100 {
        if std::fs::rename(&aside, folder).is_ok() { return true }
        std::thread::sleep(Duration::from_millis(100));
    }
    false
}

fn free_name(path: &Path) -> Option<PathBuf> {
    let name = path.file_name()?.to_string_lossy().into_owned();
    (0..100).map(|number| path.with_file_name(format!("{name}.prune-{}-{number}", std::process::id()))).find(|path| std::fs::symlink_metadata(path).is_err())
}
