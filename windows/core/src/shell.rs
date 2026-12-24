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

fn run_git(arguments: &[&str], folder: &Path, environment: &[(&str, &str)]) -> Option<Output> {
    let mut command = command("git");
    command
        // Without this, Git for Windows stops at paths over 260 characters, which node_modules is full of.
        .args(["-c", "core.longpaths=true"])
        .args(arguments)
        .current_dir(folder)
        // Git must never take the index lock behind the user's back or wait for a password.
        .env("GIT_OPTIONAL_LOCKS", "0")
        .env("GIT_TERMINAL_PROMPT", "0");
    for (name, value) in environment {
        command.env(name, value);
    }
    command.output().ok()
}

/// What git printed, or None when it failed or is not installed.
pub fn git(arguments: &[&str], folder: &Path) -> Option<String> {
    let output = run_git(arguments, folder, &[])?;
    output.status.success().then(|| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// What git printed with settings of its own, such as not letting a partial clone fetch what it is missing.
pub fn git_with(arguments: &[&str], folder: &Path, environment: &[(&str, &str)]) -> Option<String> {
    let output = run_git(arguments, folder, environment)?;
    output.status.success().then(|| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// What git printed even when it failed: `diff --no-index` answers "different" with exit status 1.
pub fn git_output(arguments: &[&str], folder: &Path) -> Option<String> {
    run_git(arguments, folder, &[]).map(|output| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// For git commands that answer yes or no through their exit status.
pub fn git_succeeds(arguments: &[&str], folder: &Path) -> bool {
    run_git(arguments, folder, &[]).is_some_and(|output| output.status.success())
}

pub fn has_git() -> bool {
    command("git").arg("--version").output().is_ok_and(|output| output.status.success())
}
