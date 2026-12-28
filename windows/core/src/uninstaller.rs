//! Starts an app's own uninstaller, and moves what it leaves behind to the Recycle Bin.
//! Call it only from the plan, after the user confirmed. The uninstaller asks its own questions; it is never run silently.

use crate::apps;
use crate::cleaner::{Note, Outcome, Reason};
use crate::disk_map::Places;
use crate::folder_size::FolderSize;
use crate::installed::{self, InstalledApp, Uninstall};
use crate::{paths, processes};
use std::collections::HashSet;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant};
use sysinfo::{ProcessRefreshKind, ProcessesToUpdate, System};

/// Long enough to read a few questions. After that Prune stops waiting; it never stops the uninstaller.
const LONGEST: Duration = Duration::from_secs(20 * 60);
/// Some uninstallers go on in a copy of themselves and take a moment to clear the list.
const GRACE: Duration = Duration::from_secs(5);

/// Closes the app the normal way first when the list says it is open, then runs its uninstaller.
pub fn close_and_uninstall(app: &InstalledApp, picked: &[PathBuf], places: &Places) -> Outcome {
    if app.is_running {
        if let Some(folder) = &app.folder {
            if let Some(reason) = apps::close_all(folder, Duration::from_secs(30)) {
                return Outcome::Skipped { reason };
            }
        }
    }
    uninstall(app, picked, places)
}

/// `picked` are the leftover folders the user left ticked in the question.
pub fn uninstall(app: &InstalledApp, picked: &[PathBuf], places: &Places) -> Outcome {
    // Look again: the app may have been opened, updated or removed since the scan.
    let Some(open) = processes::all() else { return Outcome::Skipped { reason: Reason::ProgramsUnknown } };
    let Some(current) = installed::find(places, &open).into_iter().find(|now| now.id == app.id) else { return Outcome::Skipped { reason: Reason::AlreadyGone } };
    if current.is_running { return Outcome::Skipped { reason: Reason::StillRunning } }
    if current.name != app.name || current.uninstall != app.uninstall || current.folder != app.folder { return Outcome::Skipped { reason: Reason::ChangedSinceScan } }
    let Some(command) = &current.uninstall else { return Outcome::Skipped { reason: Reason::OffLimits } };

    let before = current.folder.as_ref().map(|folder| FolderSize::measure(folder).freeable());
    match start(command) {
        Started::Yes(process) => if !wait(&process, || !installed::is_listed(&app.id)) { return Outcome::Skipped { reason: Reason::NotRemoved } },
        Started::Refused => return Outcome::Skipped { reason: Reason::NotRemoved },
        Started::No => return Outcome::Failed { reason: Reason::NotStarted },
    }
    let freed = match (before, &current.folder) {
        (Some(before), Some(folder)) => (before - FolderSize::measure(folder).freeable()).max(0),
        _ => app.app_bytes,
    };
    // Only what the user saw in the list, and only if it still belongs to this app alone and nothing works in it.
    let is_picked = |folder: &Path| picked.iter().any(|path| paths::key(path) == paths::key(folder));
    let theirs: Vec<_> = current.leftovers.iter().filter(|folder| app.leftovers.contains(folder)).filter(|folder| is_picked(folder) && folder.exists()).collect();
    let open = processes::all();
    let moved = theirs.iter().filter(|folder| open.as_ref().is_some_and(|open| !processes::is_busy(folder, open)) && recycle(folder)).count();
    let note = if theirs.len() > moved { Some(Note::LeftoversKept { count: theirs.len() - moved }) } else if moved > 0 { Some(Note::LeftoversMoved { count: moved }) } else { None };
    Outcome::Done { freed, note }
}

/// True once it is gone. False when the uninstaller and everything it started ended without removing it.
fn wait(process: &Process, is_gone: impl Fn() -> bool) -> bool {
    let started = Instant::now();
    let mut family = HashSet::from([process.id()]);
    let mut last_seen = Instant::now();
    while started.elapsed() < LONGEST {
        if is_gone() { return true }
        if process.is_running() || is_any_running(&mut family) { last_seen = Instant::now() }
        if last_seen.elapsed() > GRACE { return false }
        std::thread::sleep(Duration::from_millis(500));
    }
    false
}

/// Also learns who was started by whom, because the first program often ends early.
fn is_any_running(family: &mut HashSet<u32>) -> bool {
    let Ok(mut system) = System::new() else { return false };
    system.refresh_processes_specifics(ProcessesToUpdate::All, true, ProcessRefreshKind::nothing().without_tasks());
    let own = std::process::id();
    let mut is_running = false;
    for process in system.processes().values() {
        let pid = process.pid().as_u32();
        if pid == own || pid == 0 { continue }
        if family.contains(&pid) || process.parent().is_some_and(|parent| parent.as_u32() != own && family.contains(&parent.as_u32())) {
            family.insert(pid);
            is_running = true;
        }
    }
    is_running
}

#[cfg_attr(not(windows), allow(dead_code))]
enum Started {
    Yes(Process),
    /// The user said no when Windows asked for permission.
    Refused,
    No,
}

#[cfg(windows)]
struct Process(windows::Win32::Foundation::HANDLE);

#[cfg(windows)]
impl Process {
    fn id(&self) -> u32 {
        // SAFETY: the handle stays open until this value is dropped.
        unsafe { windows::Win32::System::Threading::GetProcessId(self.0) }
    }
    fn is_running(&self) -> bool {
        // SAFETY: as above.
        unsafe { windows::Win32::System::Threading::WaitForSingleObject(self.0, 0) == windows::Win32::Foundation::WAIT_TIMEOUT }
    }
}

#[cfg(windows)]
impl Drop for Process {
    fn drop(&mut self) {
        // SAFETY: Windows gave the handle to us, and it is closed only here.
        let _ = unsafe { windows::Win32::Foundation::CloseHandle(self.0) };
    }
}

/// Like a double click: when the uninstaller needs an administrator, Windows asks the user itself.
#[cfg(windows)]
fn start(command: &Uninstall) -> Started {
    use windows::core::{w, HSTRING, PCWSTR};
    use windows::Win32::Foundation::ERROR_CANCELLED;
    use windows::Win32::System::Com::{CoInitializeEx, COINIT_APARTMENTTHREADED};
    use windows::Win32::UI::Shell::{ShellExecuteExW, SEE_MASK_NOASYNC, SEE_MASK_NOCLOSEPROCESS, SHELLEXECUTEINFOW};
    use windows::Win32::UI::WindowsAndMessaging::SW_SHOWNORMAL;
    let program = HSTRING::from(command.program.as_path());
    let arguments = HSTRING::from(command.arguments.as_str());
    let folder = HSTRING::from(command.program.parent().unwrap_or(Path::new("")));
    let mut info = SHELLEXECUTEINFOW {
        cbSize: size_of::<SHELLEXECUTEINFOW>() as u32, fMask: SEE_MASK_NOCLOSEPROCESS | SEE_MASK_NOASYNC, lpVerb: w!("open"),
        lpFile: PCWSTR(program.as_ptr()), lpParameters: PCWSTR(arguments.as_ptr()), lpDirectory: PCWSTR(folder.as_ptr()), nShow: SW_SHOWNORMAL.0, ..Default::default()
    };
    // SAFETY: the texts outlive the call, and `cbSize` is the size of what is handed over.
    let answer = unsafe {
        let _ = CoInitializeEx(None, COINIT_APARTMENTTHREADED);
        ShellExecuteExW(&mut info)
    };
    match answer {
        Ok(()) if !info.hProcess.is_invalid() => Started::Yes(Process(info.hProcess)),
        Err(error) if error.code() == ERROR_CANCELLED.to_hresult() => Started::Refused,
        _ => Started::No,
    }
}

/// To the Recycle Bin. When something is too big for it, Windows asks before deleting it for good.
#[cfg(windows)]
pub(crate) fn recycle(folder: &Path) -> bool {
    use std::os::windows::ffi::OsStrExt;
    use windows::core::PCWSTR;
    use windows::Win32::UI::Shell::{SHFileOperationW, FOF_ALLOWUNDO, FOF_NOCONFIRMATION, FOF_NOERRORUI, FOF_WANTNUKEWARNING, FO_DELETE, SHFILEOPSTRUCTW};
    // A list of paths, so it ends with two zeros.
    let from: Vec<u16> = folder.as_os_str().encode_wide().chain([0, 0]).collect();
    let mut work = SHFILEOPSTRUCTW {
        wFunc: FO_DELETE, pFrom: PCWSTR(from.as_ptr()), fFlags: (FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_NOERRORUI | FOF_WANTNUKEWARNING).0 as u16, ..Default::default()
    };
    // SAFETY: `from` outlives the call and ends the way it should.
    let answer = unsafe { SHFileOperationW(&mut work) };
    answer == 0 && !work.fAnyOperationsAborted.as_bool() && !folder.exists()
}

// Elsewhere nothing can be installed this way; the core is built there to run its other tests.
#[cfg(not(windows))]
struct Process;
#[cfg(not(windows))]
impl Process {
    fn id(&self) -> u32 { 0 }
    fn is_running(&self) -> bool { false }
}
#[cfg(not(windows))]
fn start(_: &Uninstall) -> Started { Started::No }
/// The same Trash as the file manager's.
#[cfg(target_os = "linux")]
pub(crate) fn recycle(path: &Path) -> bool { crate::trash::put(path) }
#[cfg(not(any(windows, target_os = "linux")))]
pub(crate) fn recycle(_: &Path) -> bool { false }
