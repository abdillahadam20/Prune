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

impl RunningProcess {
    /// By its name, or by its file: on Linux a program can call itself something else, as Firefox does with "GeckoMain",
    /// and Debian names the file "firefox-esr".
    pub fn is_named(&self, name: &str) -> bool {
        let file = self.program.as_deref().and_then(Path::file_name).map(short_name).unwrap_or_default();
        self.name == name || file == name || file.strip_prefix(name).is_some_and(|rest| rest.starts_with(['-', '.']))
    }
}

/// None when the list cannot be read. Whoever deletes must then stop: unknown is not "nobody uses it".
pub fn all() -> Option<Vec<RunningProcess>> {
    let mut system = System::new().ok()?;
    let what = ProcessRefreshKind::nothing().with_exe(UpdateKind::Always).with_cwd(UpdateKind::Always).without_tasks();
    system.refresh_processes_specifics(ProcessesToUpdate::All, true, what);
    let own = std::process::id();
    let found: Vec<RunningProcess> = system.processes().values().filter(|process| process.pid().as_u32() != own).map(|process| {
        let program = process.exe().filter(|path| !path.as_os_str().is_empty()).map(real);
        RunningProcess {
            name: short_name(process.name()),
            program,
            folder: process.cwd().filter(|path| path.parent().is_some()).map(real),
        }
    }).collect();
    (!found.is_empty()).then_some(found)
}

pub(crate) fn short_name(name: &std::ffi::OsStr) -> String {
    let name = name.to_string_lossy().to_lowercase();
    name.strip_suffix(".exe").unwrap_or(&name).to_string()
}

/// A small tool of Windows or of Git, often gone a moment later. It says little about who works here.
fn is_helper(process: &RunningProcess) -> bool {
    let program = process.program.as_deref().map(crate::paths::key).unwrap_or_default().to_lowercase();
    // On Linux every program is in /usr/bin, so there only the name tells.
    if program.starts_with('/') { return ["git", "ssh", "ssh-agent", "stat", "cat", "less", "tail", "gvfsd"].contains(&process.name.as_str()) }
    !is_shell(&process.name) && ["/windows/system32/", "/windows/syswow64/", "/usr/bin/", "/mingw64/bin/", "/mingw64/libexec/"].iter().any(|place| program.contains(place))
}

pub fn is_shell(name: &str) -> bool {
    ["cmd", "powershell", "pwsh", "conhost", "openconsole", "bash", "sh", "dash", "zsh", "fish", "login"].contains(&name)
}

/// The most telling program inside `folder`: Claude first, then what is neither a shell nor a small tool.
pub fn main_in(folder: &Path, processes: &[RunningProcess]) -> Option<String> {
    let folder = &real(folder);
    let inside: Vec<&RunningProcess> = processes.iter()
        .filter(|process| process.folder.as_ref().is_some_and(|place| is_inside(place, folder))).collect();
    inside.iter().find(|process| process.name == "claude")
        .or_else(|| inside.iter().find(|process| !is_shell(&process.name) && !is_helper(process)))
        .or_else(|| inside.iter().find(|process| is_shell(&process.name)))
        .or(inside.first()).map(|process| process.name.clone())
}

/// Anything that works in the folder or was started from it.
pub fn is_busy(folder: &Path, processes: &[RunningProcess]) -> bool {
    let folder = &real(folder);
    processes.iter().any(|process| [&process.folder, &process.program].into_iter().flatten().any(|place| is_inside(place, folder)))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_the_program_that_matters() {
        let process = |name: &str, program: &str| RunningProcess { name: name.into(), program: Some(program.into()), folder: Some("/r/w/web".into()) };
        let (stat, shell, node) = (process("stat", "C:/Program Files/Git/usr/bin/stat.exe"), process("pwsh", "C:/pwsh.exe"), process("node", "C:/nodejs/node.exe"));
        let main = |list: &[&RunningProcess]| main_in(Path::new("/r/w"), &list.iter().map(|one| (*one).clone()).collect::<Vec<_>>());
        assert_eq!(main(&[&stat, &shell, &node]).as_deref(), Some("node"));
        assert_eq!(main(&[&stat, &shell]).as_deref(), Some("pwsh"));
        let (git, linux) = (process("git", "/usr/bin/git"), process("node", "/usr/bin/node"));
        assert_eq!(main(&[&git, &linux]).as_deref(), Some("node"));
        let firefox = |name: &str, program: &str| process(name, program).is_named("firefox");
        assert!(firefox("geckomain", "/usr/lib/firefox/firefox") && firefox("x", "/usr/lib/firefox-esr/firefox-esr") && !firefox("node", "/opt/firefoxes/node"));
        // Still in use, even when it is only a small tool.
        assert_eq!(main(&[&stat]).as_deref(), Some("stat"));
    }
}
