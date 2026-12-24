use crate::paths::{is_inside, real};
use std::path::{Path, PathBuf};
use sysinfo::{ProcessRefreshKind, ProcessesToUpdate, System, UpdateKind};

#[derive(Clone, Debug, PartialEq)]
pub struct RunningProcess {
    /// "chrome", without ".exe" and in small letters.
    pub name: String,
    pub program: Option<PathBuf>,
    /// The folder it works in. Windows hides this for programs of other users.
    pub folder: Option<PathBuf>,
}

/// None when the list cannot be read. Whoever deletes must then stop: unknown is not "nobody uses it".
pub fn all() -> Option<Vec<RunningProcess>> {
    let mut system = System::new().ok()?;
    let what = ProcessRefreshKind::nothing().with_exe(UpdateKind::Always).with_cwd(UpdateKind::Always).without_tasks();
    system.refresh_processes_specifics(ProcessesToUpdate::All, true, what);
    let own = std::process::id();
    let found: Vec<RunningProcess> = system.processes().values().filter(|process| process.pid().as_u32() != own).map(|process| {
        let program = process.exe().filter(|path| !path.as_os_str().is_empty()).map(real);
        let name = process.name().to_string_lossy().to_lowercase();
        RunningProcess {
            name: name.strip_suffix(".exe").unwrap_or(&name).to_string(),
            program,
            folder: process.cwd().filter(|path| path.parent().is_some()).map(real),
        }
    }).collect();
    (!found.is_empty()).then_some(found)
}

pub fn is_shell(name: &str) -> bool {
    ["cmd", "powershell", "pwsh", "conhost", "openconsole", "bash", "sh", "zsh", "fish", "login"].contains(&name)
}

/// The most telling program inside `folder`: Claude first, a bare shell last.
pub fn main_in(folder: &Path, processes: &[RunningProcess]) -> Option<String> {
    let folder = &real(folder);
    let inside: Vec<&String> = processes.iter()
        .filter(|process| process.folder.as_ref().is_some_and(|place| is_inside(place, folder)))
        .map(|process| &process.name).collect();
    inside.iter().find(|name| name.as_str() == "claude")
        .or_else(|| inside.iter().find(|name| !is_shell(name)))
        .or(inside.first()).map(|name| name.to_string())
}

/// Anything that works in the folder or was started from it.
pub fn is_busy(folder: &Path, processes: &[RunningProcess]) -> bool {
    let folder = &real(folder);
    processes.iter().any(|process| [&process.folder, &process.program].into_iter().flatten().any(|place| is_inside(place, folder)))
}
