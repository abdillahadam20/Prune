use std::path::Path;
use std::process::{Command, Output, Stdio};

/// A command that shows no console window of its own.
pub fn command(program: &str) -> Command {
    let mut command = Command::new(program);
    command.stdin(Stdio::null());
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        command.creation_flags(CREATE_NO_WINDOW);
    }
    command
}

fn run_git(arguments: &[&str], folder: &Path) -> Option<Output> {
    command("git")
        // Without this, Git for Windows stops at paths over 260 characters, which node_modules is full of.
        .args(["-c", "core.longpaths=true"])
        .args(arguments)
        .current_dir(folder)
        // Git must never take the index lock behind the user's back or wait for a password.
        .env("GIT_OPTIONAL_LOCKS", "0")
        .env("GIT_TERMINAL_PROMPT", "0")
        .output()
        .ok()
}

/// What git printed, or None when it failed or is not installed.
pub fn git(arguments: &[&str], folder: &Path) -> Option<String> {
    let output = run_git(arguments, folder)?;
    output.status.success().then(|| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// For git commands that answer yes or no through their exit status.
pub fn git_succeeds(arguments: &[&str], folder: &Path) -> bool {
    run_git(arguments, folder).is_some_and(|output| output.status.success())
}

pub fn has_git() -> bool {
    command("git").arg("--version").output().is_ok_and(|output| output.status.success())
}
