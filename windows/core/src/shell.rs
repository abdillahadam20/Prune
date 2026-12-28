use std::path::Path;
use std::process::{Command, Output, Stdio};
use std::time::{Duration, Instant};

/// A command that shows no console window of its own.
pub fn command(program: &str) -> Command {
    let mut command = Command::new(program);
    command.stdin(Stdio::null());
    #[cfg(target_os = "linux")]
    without_our_libraries(&mut command);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const CREATE_NO_WINDOW: u32 = 0x0800_0000;
        command.creation_flags(CREATE_NO_WINDOW);
    }
    command
}

/// Starts something that goes on by itself, such as a window.
pub fn start(command: &mut Command) -> Result<(), String> {
    let mut child = command.spawn().map_err(|error| error.to_string())?;
    // Elsewhere than on Windows an ended program stays on the list until someone asks how it ended.
    if !cfg!(windows) { std::thread::spawn(move || child.wait()); }
    Ok(())
}

/// An AppImage brings its own libraries and points every program it starts at them. Those of the system would break on that.
#[cfg(target_os = "linux")]
fn without_our_libraries(command: &mut Command) {
    let Some(own) = std::env::var_os("APPDIR").filter(|folder| !folder.is_empty()) else { return };
    let own = own.to_string_lossy().into_owned();
    for (name, value) in std::env::vars_os() {
        let value = value.to_string_lossy();
        if !value.contains(&own) || name == "APPDIR" { continue }
        let kept: Vec<&str> = value.split(':').filter(|part| !part.is_empty() && !part.starts_with(&own)).collect();
        if kept.is_empty() { command.env_remove(&name); } else { command.env(&name, kept.join(":")); }
    }
}

/// Runs a tool and waits at most `wait`, then kills that child only. Stdout is read on a thread of its own,
/// so a long answer cannot block. None when it failed, was stopped, or could not start.
pub fn run_within(program: &Path, arguments: &[&str], folder: Option<&Path>, environment: &[(&str, String)], wait: Duration) -> Option<String> {
    let mut command = command(&program.to_string_lossy());
    command.args(arguments).stdout(Stdio::piped()).stderr(Stdio::null());
    if let Some(folder) = folder { command.current_dir(folder); }
    for (name, value) in environment { command.env(name, value); }
    let mut child = command.spawn().ok()?;
    let mut pipe = child.stdout.take()?;
    let reader = std::thread::spawn(move || {
        use std::io::Read;
        let mut text = String::new();
        pipe.read_to_string(&mut text).ok().map(|_| text)
    });
    let start = Instant::now();
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break Some(status),
            Ok(None) => {}
            Err(_) => break None,
        }
        if start.elapsed() >= wait { break None }
        std::thread::sleep(Duration::from_millis(50));
    };
    if status.is_none() {
        let _ = child.kill();
        let _ = child.wait();
    }
    // Only a finished tool is read to the end: something it started may still hold the pipe of a stopped one.
    if status?.success() { reader.join().ok().flatten() } else { None }
}

/// Reads a project without starting any program the project itself names. A `.git` folder can come out of
/// someone else's zip, and Prune looks at every project it finds without being asked.
fn run_git(arguments: &[&str], folder: &Path) -> Option<Output> {
    // Only these hold files on disk against git's own copy, and so send them through filters.
    let reads_files = arguments.iter().any(|word| ["status", "diff", "remove", "hash-object"].contains(word));
    let mut filters = if reads_files { filter_guards(folder)? } else { vec![] };
    // Git looks at the task it is about to remove, and that folder can have settings that the project itself does not show.
    if arguments.contains(&"remove") {
        let removed = Path::new(arguments.last()?);
        if removed.exists() { filters.extend(filter_guards(removed)?) }
    }
    start_git(&filters, arguments, folder)
}

fn start_git(guards: &[String], arguments: &[&str], folder: &Path) -> Option<Output> {
    command("git")
        // Without this, Git for Windows stops at paths over 260 characters, which node_modules is full of.
        .args(["-c", "core.longpaths=true"])
        .args(["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "log.showSignature=false"])
        // A diff of a project inside this one would start a second git, without these limits.
        .args(["-c", "diff.submodule=short"])
        .args(guards)
        .args(arguments)
        .current_dir(folder)
        // Git must never take the index lock behind the user's back or wait for a password.
        .env("GIT_OPTIONAL_LOCKS", "0")
        .env("GIT_TERMINAL_PROMPT", "0")
        // Nor go online: a project can name the program that git would fetch missing files with.
        .env("GIT_NO_LAZY_FETCH", "1")
        .env("GIT_ALLOW_PROTOCOL", "none")
        // In some languages git leaves out settings whose names are not proper text, instead of listing them.
        .env("LC_ALL", "C")
        .output().ok()
}

/// Switches off the filters a project brings along. Those the user set up for the whole PC, such as Git LFS, stay.
/// None when git cannot tell which there are.
fn filter_guards(folder: &Path) -> Option<Vec<String>> {
    let wanted = r"^(filter\..*\.(clean|smudge|process)|lfs\.extension\..*)$";
    let found = start_git(&[], &["config", "-z", "--show-scope", "--name-only", "--get-regexp", wanted], folder)?;
    // 1 means there are none.
    if !matches!(found.status.code(), Some(0 | 1)) { return None }
    let text = String::from_utf8(found.stdout).ok().filter(|text| text.is_ascii())?;
    let words: Vec<&str> = text.split('\0').collect();
    let settings: Vec<(bool, &str)> = words.as_chunks::<2>().0.iter().map(|[scope, key]| (["local", "worktree"].contains(scope), *key)).collect();
    // An extension of the project's own would run through the user's LFS filter, so then none is used.
    let has_extension = settings.iter().any(|(is_own, key)| *is_own && key.starts_with("lfs."));
    let mut names: Vec<&str> = settings.iter().filter(|(is_own, _)| *is_own || has_extension)
        .filter_map(|(_, key)| Some(key.strip_prefix("filter.")?.rsplit_once('.')?.0)).collect();
    names.sort_unstable();
    names.dedup();
    // Git would read such a name as another setting.
    if names.iter().any(|name| name.contains('=')) { return None }
    Some(names.iter().flat_map(|name| ["clean=", "smudge=", "process=", "required=false"].map(|part| format!("filter.{name}.{part}")))
        .flat_map(|setting| ["-c".to_string(), setting]).collect())
}

/// `git status --porcelain`, also for the projects inside this one. Git would look into those itself, with their settings.
pub fn git_status(options: &[&str], folder: &Path) -> Option<String> { status_at(options, folder, 0) }

fn status_at(options: &[&str], folder: &Path, depth: usize) -> Option<String> {
    let mut status = git(&[&["status", "--porcelain", "--ignore-submodules=dirty"], options].concat(), folder)?;
    if !folder.join(".gitmodules").exists() { return Some(status) }
    let end = if options.contains(&"-z") { '\0' } else { '\n' };
    for line in git(&["ls-files", "--stage", "-z"], folder)?.split('\0').filter(|line| line.starts_with("160000 ")) {
        let Some((_, path)) = line.split_once('\t') else { continue };
        let inner = folder.join(path);
        if !inner.join(".git").exists() { continue }
        // Deeper than anyone nests them, so perhaps made to go on forever. Not looked at means changed.
        let is_changed = depth >= 5 || !status_at(&[], &inner, depth + 1)?.is_empty();
        if is_changed && !status.split(end).any(|entry| entry.get(3..) == Some(path)) { status.push_str(&format!(" M {path}{end}")) }
    }
    Some(status)
}

/// What git printed, or None when it failed or is not installed.
pub fn git(arguments: &[&str], folder: &Path) -> Option<String> {
    let output = run_git(arguments, folder)?;
    output.status.success().then(|| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// What git printed even when it failed: `diff --no-index` answers "different" with exit status 1.
pub fn git_output(arguments: &[&str], folder: &Path) -> Option<String> {
    run_git(arguments, folder).map(|output| String::from_utf8_lossy(&output.stdout).into_owned())
}

/// For git commands that answer yes or no through their exit status.
pub fn git_succeeds(arguments: &[&str], folder: &Path) -> bool {
    run_git(arguments, folder).is_some_and(|output| output.status.success())
}

pub fn has_git() -> bool {
    command("git").arg("--version").output().is_ok_and(|output| output.status.success())
}
