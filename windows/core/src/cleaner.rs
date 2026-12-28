//! Everything here deletes, for good unless it says otherwise. Call it only from the plan, after the user confirmed.

use crate::caches::{Cache, Places};
use crate::folder_size::FolderSize;
use crate::folder_contents::{self, FolderEntry, Guard, Kind};
use crate::folders::{self, FolderWork};
use crate::shell::{git, git_succeeds};
use crate::work::{inspect_repo, now, WorkCategory, WorkItem, WorkState};
use crate::{paths, processes, uninstaller};
use serde::Serialize;
use std::path::{Path, PathBuf};
#[cfg(not(target_os = "linux"))]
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
pub enum Note { BranchKept, EntriesKept { count: usize }, LeftoversMoved { count: usize }, LeftoversKept { count: usize }, HelpersRunning { count: usize },
    /// Windows may get the room back much later.
    InsideDocker }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Reason {
    AlreadyGone, ProgramsUnknown, ChangedSinceScan, InUseOrEmpty, FilesOpen, GitRefused, NotPermitted,
    AlreadyClosed, OffLimits, ProgramRunning, NotResponding, StillOpen, StillRunning, NotRemoved, NotStarted,
    /// The file it was a copy of is gone or different now.
    TwinGone,
    DockerClosed, DockerRefused,
}

/// Looks at the worktree again first: the scan the user saw may be minutes old.
pub fn remove_worktree(item: &WorkItem) -> Outcome {
    let path = &item.worktree.path;
    let Some(processes) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let found = inspect_repo(&item.repo, &processes).into_iter().find(|now| paths::key(&now.worktree.path) == paths::key(path));
    let Some(mut current) = found else { return Outcome::Skipped { reason: Reason::AlreadyGone } };
    // Counts only while the last commit is still the one GitHub merged.
    current.pull_request = item.pull_request.clone();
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
    // Git holds no proof of a squash merge, so the branch stays as a safety net.
    if current.is_merged_on_github() { return Outcome::Done { freed, note: Some(Note::BranchKept) } }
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
    if !remove(path, way) {
        let freed = (before - FolderSize::measure(path).freeable()).max(0);
        return if freed == 0 { Outcome::Failed { reason: Reason::NotPermitted } } else { Outcome::Done { freed, note: Some(Note::LeftoversKept { count: 1 }) } };
    }
    // In the Recycle Bin git's record stays, so putting the folder back makes it work again.
    if way == Way::Permanent { git(&["worktree", "remove", "--", &path.to_string_lossy()], &item.repo); }
    Outcome::Done { freed: before, note: current.worktree.branch.is_some().then_some(Note::BranchKept) }
}

/// Removes a plain folder, or the files lying in one, because the user picked it by hand.
pub fn remove_folder(work: &FolderWork, way: Way) -> Outcome {
    if !work.path.exists() { return Outcome::Skipped { reason: Reason::AlreadyGone } }
    // The question showed this size and this last change, so nothing may have been added since.
    let is_same = folders::again(work, now()).is_some_and(|now| now.latest == work.latest && now.bytes == work.bytes);
    if !is_same { return Outcome::Skipped { reason: Reason::ChangedSinceScan } }
    let targets = if work.is_loose { folders::loose_files(&work.path) } else {
        // A git project holds its whole history. It is never part of a plain folder in the list.
        if folders::holds_git(&work.path) { return Outcome::Skipped { reason: Reason::OffLimits } }
        let Some(open) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
        if processes::is_busy(&work.path, &open) { return Outcome::Skipped { reason: Reason::StillRunning } }
        if !is_free(&work.path) { return Outcome::Skipped { reason: Reason::FilesOpen } }
        vec![work.path.clone()]
    };
    let (mut freed, mut kept) = (0, 0);
    for path in targets {
        let before = FolderSize::measure(&path).freeable();
        if remove(&path, way) { freed += before } else {
            kept += 1;
            freed += (before - FolderSize::measure(&path).freeable()).max(0);
        }
    }
    if freed == 0 && kept > 0 { return Outcome::Failed { reason: Reason::NotPermitted } }
    Outcome::Done { freed, note: (kept > 0).then_some(Note::EntriesKept { count: kept }) }
}

/// Removes one file or folder the user ticked while looking through a folder.
pub fn remove_entry(entry: &FolderEntry, way: Way, guard: &Guard) -> Outcome {
    let path = &entry.path;
    if std::fs::symlink_metadata(path).is_err() { return Outcome::Skipped { reason: Reason::AlreadyGone } }
    let Some(now) = folder_contents::again(entry, guard) else { return Outcome::Skipped { reason: Reason::ChangedSinceScan } };
    if now.blocker.is_some() { return Outcome::Skipped { reason: Reason::OffLimits } }
    if !folder_contents::is_unchanged(entry, &now) { return Outcome::Skipped { reason: Reason::ChangedSinceScan } }
    // It was offered because the other one stays, so that one must still be there.
    if entry.twin.as_ref().is_some_and(|twin| !folder_contents::are_twins(path, twin)) { return Outcome::Skipped { reason: Reason::TwinGone } }
    if entry.kind == Kind::Folder {
        let Some(open) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
        if processes::is_busy(path, &open) { return Outcome::Skipped { reason: Reason::StillRunning } }
        if !is_free(path) { return Outcome::Skipped { reason: Reason::FilesOpen } }
    }
    let before = FolderSize::measure(path).freeable();
    if remove(path, way) { return Outcome::Done { freed: before, note: None } }
    let freed = (before - FolderSize::measure(path).freeable()).max(0);
    if freed == 0 { Outcome::Failed { reason: Reason::NotPermitted } } else { Outcome::Done { freed, note: Some(Note::LeftoversKept { count: 1 }) } }
}

fn remove(path: &Path, way: Way) -> bool {
    match way {
        Way::RecycleBin => uninstaller::recycle(path),
        Way::Permanent => if path.is_dir() { std::fs::remove_dir_all(path) } else { std::fs::remove_file(path) }.is_ok(),
    }
}

pub fn clean(cache: &'static Cache, places: &Places) -> Outcome {
    let Some(processes) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let contents = cache.contents(places, &processes);
    let Some(open) = Open::now() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    if contents.is_empty() { return Outcome::Skipped { reason: Reason::InUseOrEmpty } }
    let (mut freed, mut kept) = (0, 0);
    for path in contents {
        let before = FolderSize::measure(&path).freeable();
        if !open.leaves(&path) { kept += 1; continue }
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

/// What is open right now. Windows guards open files itself; Linux would let them be deleted, so there Prune looks.
#[cfg(target_os = "linux")]
struct Open { paths: std::collections::HashSet<PathBuf>, mounts: Vec<crate::linux::Mount> }
#[cfg(not(target_os = "linux"))]
struct Open;

#[cfg(target_os = "linux")]
impl Open {
    fn now() -> Option<Open> { Some(Open { paths: crate::linux::open_paths()?, mounts: crate::linux::mounts()? }) }
    /// Nothing in it is open, and no other disk is mounted in it.
    fn leaves(&self, path: &Path) -> bool {
        let path = paths::real(path);
        !crate::linux::holds_mount(&path, &self.mounts) && !self.paths.iter().any(|open| open.starts_with(&path))
    }
}
#[cfg(not(target_os = "linux"))]
impl Open {
    fn now() -> Option<Open> { Some(Open) }
    fn leaves(&self, _: &Path) -> bool { true }
}

#[cfg(target_os = "linux")]
fn is_free(folder: &Path) -> bool { Open::now().is_some_and(|open| open.leaves(folder)) }

/// True when nothing in the folder is open. Windows refuses to rename a folder with an open file in it,
/// or one a program works in, so a rename there and back asks exactly that and changes nothing.
#[cfg(not(target_os = "linux"))]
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
