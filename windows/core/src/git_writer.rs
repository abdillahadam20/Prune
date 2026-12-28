//! Commits, pushes and fetches for the Git screen, each only on a click.
//! Nothing here forces, rewrites or discards.

use crate::branches::Branch;
use crate::shell::{command, git};
use crate::sign_in::SignIn;
use crate::working_copy::{self, ChangedFile, ChangedKind, WorkingCopy};
use serde::Serialize;
use std::collections::HashSet;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};
use std::process::{Child, Stdio};
use std::sync::atomic::{AtomicU32, Ordering};
use std::sync::mpsc;
use std::time::{Duration, Instant};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase", rename_all_fields = "camelCase", tag = "kind")]
pub enum GitOutcome {
    Done,
    /// The branch or its commits are no longer the ones the user saw, so nothing was touched.
    ChangedMeanwhile,
    /// The server has commits this folder lacks.
    ServerIsAhead,
    /// Both sides have commits of their own. Joining them is a decision for the user's git app.
    Diverged,
    /// The folder is on no branch and has commits no branch or tag holds, so switching would hide them.
    WouldLoseCommits,
    /// The server asked for a sign-in the user has not given yet.
    NotSignedIn { sign_in: SignIn },
    /// The server could not be reached at all.
    Offline,
    /// It took too long and was stopped.
    TimedOut,
    /// Git's own words, or those of a hook.
    Failed { words: String },
}

use GitOutcome::{ChangedMeanwhile, Done};

/// Records exactly the given files as they are on disk. What the user staged elsewhere stays staged.
pub fn commit(files: &[ChangedFile], summary: &str, body: &str, copy: &WorkingCopy) -> GitOutcome {
    let Some(now) = unchanged(copy).filter(|now| now.branch.is_some()) else { return ChangedMeanwhile };
    let known = git(&["ls-files", "-z"], &now.folder).unwrap_or_default();
    let known: HashSet<&str> = known.split('\0').collect();
    let paths: Vec<&str> = files.iter().map(|file| file.path.as_str()).collect();
    // Also files whose removal is staged: git no longer lists them, but the last commit has them.
    let new: Vec<&str> = files.iter().filter(|file| file.kind == ChangedKind::Added && !known.contains(file.path.as_str())).map(|file| file.path.as_str()).collect();
    // No files would mean "all of them" to git.
    if paths.is_empty() { return ChangedMeanwhile }
    let (list, new_list) = match (PathList::new(&paths), PathList::new(&new)) {
        (Ok(list), Ok(new_list)) => (list, new_list),
        (Err(error), _) | (_, Err(error)) => return GitOutcome::Failed { words: error.to_string() },
    };
    let (from, from_new) = (list.option(), new_list.option());
    // Git commits only files it has heard of.
    if !new.is_empty() {
        let added = run(&["add", "--intent-to-add", &from_new, "--pathspec-file-nul"], &now.folder, LONG);
        if added != Done { return added }
    }
    let mut arguments = vec!["commit", "--only", "-m", summary];
    if !body.trim().is_empty() { arguments.extend(["-m", body]) }
    arguments.extend([from.as_str(), "--pathspec-file-nul"]);
    let outcome = run(&arguments, &now.folder, LONG);
    // As it was before, when a hook said no.
    if outcome != Done && !new.is_empty() { run(&["reset", "--quiet", &from_new, "--pathspec-file-nul"], &now.folder, LONG); }
    outcome
}

/// Always to the branch of the same name: a task made from origin/main often follows main, and must not land there.
pub fn push(copy: &WorkingCopy) -> GitOutcome {
    let (Some(branch), Some(remote), Some(now)) = (&copy.branch, &copy.remote, working_copy::read(&copy.folder)) else { return ChangedMeanwhile };
    if now.branch != copy.branch || now.head != copy.head || now.remote != copy.remote { return ChangedMeanwhile }
    let outcome = run(&["push", "--set-upstream", remote, &format!("refs/heads/{branch}:refs/heads/{branch}")], &copy.folder, LONG);
    if let GitOutcome::Failed { words } = &outcome {
        if words.contains("[rejected]") && (words.contains("fetch first") || words.contains("non-fast-forward")) { return GitOutcome::ServerIsAhead }
    }
    explain(outcome, remote, &copy.folder, true)
}

/// Asks the server for news, and moves the branch forward when that needs no merge.
pub fn update(copy: &WorkingCopy) -> GitOutcome {
    let (Some(branch), Some(remote)) = (&copy.branch, &copy.remote) else { return ChangedMeanwhile };
    let fetched = run(&["fetch", remote], &copy.folder, Duration::from_secs(180));
    if fetched != Done { return explain(fetched, remote, &copy.folder, false) }
    let Some(now) = working_copy::read(&copy.folder).filter(|now| now.branch == copy.branch && !now.is_unfinished) else { return ChangedMeanwhile };
    if now.behind == 0 { return Done }
    if now.ahead > 0 { return GitOutcome::Diverged }
    // Git refuses when this would overwrite a file that is not committed.
    run(&["merge", "--ff-only", "--no-overwrite-ignore", &format!("refs/remotes/{remote}/{branch}")], &copy.folder, LONG)
}

/// Moves the folder to another branch. Open work comes along; when it is in the way, git's refusal is the answer.
pub fn switch_to(branch: &Branch, copy: &WorkingCopy) -> GitOutcome {
    // A detached folder is allowed here: switching is the way out of it.
    let Some(now) = unchanged(copy) else { return ChangedMeanwhile };
    // A detached folder whose commits no branch or tag holds would lose them from every list.
    if now.branch.is_none() && !now.head.is_empty() {
        let keeping = git(&["for-each-ref", "--count=1", "--contains", &now.head, "refs/heads", "refs/remotes", "refs/tags"], &now.folder);
        if keeping.is_none_or(|refs| refs.trim().is_empty()) { return GitOutcome::WouldLoseCommits }
    }
    // "-Cmain" can be the name of a branch, and to git it means "start main over from here".
    if branch.name.starts_with('-') { return GitOutcome::Failed { words: format!("fatal: invalid branch name: {}", branch.name) } }
    // A file ignored here may be tracked on the other side, such as the user's own .env: git must refuse, not replace it.
    let mut arguments = vec!["switch", "--no-guess", "--no-overwrite-ignore"];
    let source;
    if let Some(remote) = &branch.remote {
        // What lives only on the server needs a local twin that keeps following it.
        source = format!("refs/remotes/{remote}/{}", branch.name);
        arguments.extend(["--create", &branch.name, "--track", &source]);
    } else {
        arguments.push(&branch.name);
    }
    run(&arguments, &now.folder, LONG)
}

/// Starts a new branch where the folder is now, with the open work kept.
pub fn create(name: &str, copy: &WorkingCopy) -> GitOutcome {
    let Some(now) = unchanged(copy) else { return ChangedMeanwhile };
    // Git knows its own rules best, and its words are the ones to show.
    let allowed = run(&["check-ref-format", "--branch", name], &now.folder, LONG);
    if allowed != Done { return allowed }
    // Without --no-track the new branch would aim for wherever the old one is pushed.
    run(&["switch", "--no-track", "--create", name], &now.folder, LONG)
}

/// The project as it is now, if it is still what the user saw.
fn unchanged(copy: &WorkingCopy) -> Option<WorkingCopy> {
    working_copy::read(&copy.folder).filter(|now| now.branch == copy.branch && now.head == copy.head && !now.is_unfinished)
}

/// Hooks may run a whole test suite.
const LONG: Duration = Duration::from_secs(900);

fn run(arguments: &[&str], folder: &Path, limit: Duration) -> GitOutcome {
    let started = command("git").args(["-c", "core.longpaths=true", "--literal-pathspecs"]).args(arguments).current_dir(folder)
        // Nobody is there to answer an editor or a prompt. A sign-in window of Git for Windows still opens.
        .env("GIT_TERMINAL_PROMPT", "0").env("GIT_EDITOR", "true")
        // The words are read by Prune, so they must be English whatever Windows is set to.
        .env("LANGUAGE", "en")
        .stdout(Stdio::piped()).stderr(Stdio::piped()).spawn();
    let mut child = match started { Ok(child) => child, Err(error) => return GitOutcome::Failed { words: error.to_string() } };
    // Both at once: a program that fills one pipe while the other is being read would wait forever.
    let (out, err) = (collect(child.stdout.take()), collect(child.stderr.take()));
    let deadline = Instant::now() + limit;
    let status = loop {
        match child.try_wait() {
            Ok(Some(status)) => break status,
            Ok(None) if Instant::now() < deadline => std::thread::sleep(Duration::from_millis(20)),
            Ok(None) => { stop(&mut child); return GitOutcome::TimedOut }
            Err(error) => return GitOutcome::Failed { words: error.to_string() },
        }
    };
    if status.success() { return Done }
    // A helper that git left running may hold the pipe open, so do not wait for it forever.
    let words = |pipe: mpsc::Receiver<String>| pipe.recv_timeout(Duration::from_secs(5)).unwrap_or_default();
    let (out, err) = (words(out), words(err));
    GitOutcome::Failed { words: clean(if err.trim().is_empty() { &out } else { &err }) }
}

fn collect(pipe: Option<impl Read + Send + 'static>) -> mpsc::Receiver<String> {
    let (send, receive) = mpsc::channel();
    std::thread::spawn(move || {
        let mut bytes = vec![];
        if let Some(mut pipe) = pipe { let _ = pipe.read_to_end(&mut bytes); }
        let _ = send.send(String::from_utf8_lossy(&bytes).into_owned());
    });
    receive
}

/// On Windows the git that was started only starts the real one, so everything below it has to stop too.
fn stop(child: &mut Child) {
    #[cfg(windows)]
    let _ = command("taskkill").args(["/T", "/F", "/PID", &child.id().to_string()]).output();
    let _ = child.kill();
    let _ = child.wait();
}

/// A push or an update that failed only for want of a sign-in, or of a connection, says so.
/// Everything else keeps git's own words.
fn explain(outcome: GitOutcome, remote: &str, folder: &Path, pushing: bool) -> GitOutcome {
    let GitOutcome::Failed { words } = &outcome else { return outcome };
    if words.contains("Could not resolve host") { return GitOutcome::Offline }
    let mut arguments = vec!["remote", "get-url"];
    if pushing { arguments.push("--push") }
    arguments.push(remote);
    match git(&arguments, folder).and_then(|address| SignIn::needed(words, address.trim())) {
        Some(sign_in) => GitOutcome::NotSignedIn { sign_in },
        None => outcome,
    }
}

/// An address may carry a password or token, which must not show on screen.
pub fn clean(words: &str) -> String {
    let mut parts = words.trim().split("://");
    let mut cleaned = parts.next().unwrap_or_default().to_string();
    for part in parts {
        let end = part.find(|character: char| character == '/' || character.is_whitespace()).unwrap_or(part.len());
        let secret = part[..end].rfind('@').map_or(0, |at| at + 1);
        cleaned.push_str("://");
        cleaned.push_str(&part[secret..]);
    }
    cleaned
}

/// Paths for git in a file of their own, because a command line has an end. Gone afterwards.
struct PathList(PathBuf);

impl PathList {
    fn new(paths: &[&str]) -> std::io::Result<PathList> {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let time = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_or(0, |time| time.as_nanos());
        let path = std::env::temp_dir().join(format!("prune-files-{}-{time}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
        let mut file = std::fs::File::options().write(true).create_new(true).open(&path)?;
        let list = PathList(path);
        file.write_all(paths.join("\0").as_bytes())?;
        Ok(list)
    }

    fn option(&self) -> String { format!("--pathspec-from-file={}", self.0.display()) }
}

impl Drop for PathList {
    fn drop(&mut self) { let _ = std::fs::remove_file(&self.0); }
}
