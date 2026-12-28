//! Deletes for real, but only in folders made for the test.

mod common;
use common::Sandbox;
use prune_core::caches::{find, Places};
use prune_core::cleaner::{clean, remove_folder, remove_open_task, remove_worktree, Note, Outcome, Reason, Way};
use prune_core::folders::{again, recent, FolderWork, Place};
use prune_core::processes::RunningProcess;
use prune_core::pull_requests::{PullRequest, PullState};
use prune_core::work::{inspect_repo, now, WorkCategory, WorkItem};
use std::fs::File;
use std::time::Duration;

fn merged(sandbox: &Sandbox) -> WorkItem {
    let repo = sandbox.repo();
    sandbox.commit("fix", "a.txt");
    sandbox.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "fix"]);
    inspect_repo(&repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap()
}

fn places(sandbox: &Sandbox) -> Places {
    let local = sandbox.0.join("Local");
    Places { home: sandbox.0.clone(), temp: local.join("Temp"), local, roaming: sandbox.0.join("Roaming") }
}

/// Where npm and Chrome keep their caches in the folders of a test.
const NPM: &str = if cfg!(target_os = "linux") { ".npm" } else { "Local/npm-cache" };
const CHROME: &str = if cfg!(target_os = "linux") { "Local/google-chrome" } else { "Local/Google/Chrome/User Data" };

const CHANGED: Outcome = Outcome::Skipped { reason: Reason::ChangedSinceScan };

#[test]
fn removes_a_merged_worktree_and_its_branch() {
    let sandbox = Sandbox::new();
    let item = merged(&sandbox);
    sandbox.write("fix/node_modules/x/index.js", &"x".repeat(500_000));
    let Outcome::Done { freed, note: None } = remove_worktree(&item) else { panic!("not removed") };
    assert!(freed >= 500_000);
    assert!(!sandbox.0.join("fix").exists() && sandbox.0.join("app/a.txt").exists());
    assert_eq!(prune_core::shell::git(&["branch", "--list", "fix"], &item.repo).unwrap(), "");
    assert_eq!(remove_worktree(&item), Outcome::Skipped { reason: Reason::AlreadyGone });
}

#[test]
fn keeps_what_changed_after_the_scan() {
    let sandbox = Sandbox::new();
    let item = merged(&sandbox);
    sandbox.write("fix/new.txt", "x");
    assert_eq!(remove_worktree(&item), CHANGED);
    sandbox.git("fix", &["add", "."]);
    sandbox.git("fix", &["commit", "-qm", "late"]);
    assert_eq!(remove_worktree(&item), CHANGED);
    assert!(sandbox.0.join("fix/new.txt").exists());
}

#[test]
fn keeps_files_that_exist_nowhere_else_and_locked_folders() {
    let sandbox = Sandbox::new();
    let item = merged(&sandbox);
    sandbox.write("fix/.env", "SECRET=1");
    assert_eq!(remove_worktree(&item), CHANGED);
    std::fs::remove_file(sandbox.0.join("fix/.env")).unwrap();
    sandbox.git("app", &["worktree", "lock", "../fix"]);
    assert_eq!(remove_worktree(&item), CHANGED);
    assert!(sandbox.0.join("fix/a.txt").exists());
}

/// A task with a commit of its own and a file that is not committed.
fn open_task(sandbox: &Sandbox) -> WorkItem {
    let repo = sandbox.repo();
    sandbox.commit("fix", "a.txt");
    sandbox.write("fix/draft.txt", "not committed");
    inspect_repo(&repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap()
}

#[test]
fn deletes_an_open_task_but_keeps_its_branch() {
    let sandbox = Sandbox::new();
    let item = open_task(&sandbox);
    assert!(matches!(remove_open_task(&item, Way::Permanent), Outcome::Done { note: Some(Note::BranchKept), .. }));
    assert!(!sandbox.0.join("fix").exists());
    assert_eq!(inspect_repo(&item.repo, &[]).len(), 1);
    assert_eq!(prune_core::shell::git(&["log", "--format=%s", "-1", "fix"], &item.repo).unwrap().trim(), "a.txt");
    assert_eq!(remove_open_task(&item, Way::Permanent), Outcome::Skipped { reason: Reason::AlreadyGone });
}

#[test]
fn keeps_an_open_task_that_changed_or_is_locked() {
    let sandbox = Sandbox::new();
    let item = open_task(&sandbox);
    sandbox.write("fix/more.txt", "x");
    assert_eq!(remove_open_task(&item, Way::Permanent), CHANGED);
    std::fs::remove_file(sandbox.0.join("fix/more.txt")).unwrap();
    sandbox.git("app", &["worktree", "lock", "../fix"]);
    assert_eq!(remove_open_task(&item, Way::Permanent), Outcome::Skipped { reason: Reason::OffLimits });
    let main = inspect_repo(&item.repo, &[]).into_iter().find(|item| item.worktree.is_main).unwrap();
    assert_eq!(remove_open_task(&main, Way::Permanent), Outcome::Skipped { reason: Reason::OffLimits });
    assert!(sandbox.0.join("fix/draft.txt").exists() && sandbox.0.join("app/.gitignore").exists());
}

#[cfg(any(windows, target_os = "linux"))]
#[test]
fn moves_an_open_task_to_the_recycle_bin() {
    let sandbox = Sandbox::new();
    let item = open_task(&sandbox);
    let open = File::open(sandbox.0.join("fix/draft.txt")).unwrap();
    assert_eq!(remove_open_task(&item, Way::RecycleBin), Outcome::Skipped { reason: Reason::FilesOpen });
    drop(open);
    assert!(matches!(remove_open_task(&item, Way::RecycleBin), Outcome::Done { note: Some(Note::BranchKept), .. }));
    assert!(!sandbox.0.join("fix").exists());
    // Git still knows it, for when the folder is put back.
    assert_eq!(inspect_repo(&item.repo, &[]).len(), 2);
}

#[test]
fn never_removes_the_main_folder() {
    let sandbox = Sandbox::new();
    let repo = merged(&sandbox).repo;
    let main = inspect_repo(&repo, &[]).into_iter().find(|item| item.worktree.is_main).unwrap();
    assert_eq!(remove_worktree(&main), CHANGED);
    assert!(repo.join("a.txt").exists());
}

#[test]
fn keeps_a_folder_a_program_works_in() {
    let sandbox = Sandbox::new();
    let item = merged(&sandbox);
    let (program, arguments): (_, &[&str]) = if cfg!(windows) { ("ping", &["-n", "30", "127.0.0.1"]) } else { ("sleep", &["30"]) };
    let mut running = std::process::Command::new(program).args(arguments).current_dir(sandbox.0.join("fix")).stdout(std::process::Stdio::null()).spawn().unwrap();
    std::thread::sleep(Duration::from_millis(500));
    let seen = inspect_repo(&item.repo, &prune_core::processes::all().unwrap()).into_iter().find(|item| !item.worktree.is_main).unwrap().running_program;
    let (outcome, by_hand) = (remove_worktree(&item), remove_open_task(&item, Way::Permanent));
    running.kill().unwrap();
    running.wait().unwrap();
    assert_eq!(seen.as_deref(), Some(program));
    assert_eq!(outcome, CHANGED);
    assert_eq!(by_hand, Outcome::Skipped { reason: Reason::StillRunning });
    assert!(sandbox.0.join("fix/a.txt").exists());
}

/// The case git gets wrong: on Windows it would delete everything up to the open file, on Linux also that one.
#[cfg(any(windows, target_os = "linux"))]
#[test]
fn touches_nothing_while_a_file_is_open() {
    let sandbox = Sandbox::new();
    let item = merged(&sandbox);
    sandbox.write("fix/node_modules/z/open.js", "x");
    let open = File::open(sandbox.0.join("fix/node_modules/z/open.js")).unwrap();
    assert_eq!(remove_worktree(&item), Outcome::Skipped { reason: Reason::FilesOpen });
    assert!(sandbox.0.join("fix/a.txt").exists() && sandbox.0.join("fix/.gitignore").exists());
    drop(open);
    assert!(matches!(remove_worktree(&item), Outcome::Done { .. }));
}

#[test]
fn cleans_only_the_cache_folders_of_an_app() {
    let sandbox = Sandbox::new();
    let data = CHROME;
    for file in ["Default/Cache/Cache_Data/f1", "Default/Code Cache/js/f2", "Profile 1/Cache/f3", "Default/Bookmarks", "Default/Login Data", "Local State"] {
        sandbox.write(&format!("{data}/{file}"), &"x".repeat(50_000));
    }
    let chrome = find("chrome").unwrap();
    let open = RunningProcess { name: "chrome".into(), program: None, folder: None };
    assert!(chrome.contents(&places(&sandbox), &[open]).is_empty());
    // Not through `clean`, which would skip it on a computer where Chrome is open.
    let found = chrome.contents(&places(&sandbox), &[]);
    let inside = |path: &std::path::PathBuf| path.components().any(|part| part.as_os_str() == "Cache" || part.as_os_str() == "Code Cache");
    assert!(found.len() == 3 && found.iter().all(inside), "{found:?}");
}

#[test]
fn cleans_npm_and_leaves_its_settings() {
    let sandbox = Sandbox::new();
    sandbox.write(&format!("{NPM}/_cacache/content/a"), &"x".repeat(200_000));
    sandbox.write(&format!("{NPM}/keep.txt"), "x");
    let Outcome::Done { freed, note: None } = clean(find("npm").unwrap(), &places(&sandbox)) else { panic!("not cleaned") };
    assert!(freed >= 200_000);
    assert!(sandbox.0.join(NPM).join("keep.txt").exists());
    assert_eq!(std::fs::read_dir(sandbox.0.join(NPM).join("_cacache")).unwrap().count(), 0);
}

/// Linux empties its shared temporary folder by itself.
#[cfg(not(target_os = "linux"))]
#[test]
fn keeps_new_temporary_files() {
    let sandbox = Sandbox::new();
    let old = std::time::SystemTime::now() - Duration::from_secs(8 * 24 * 3600);
    for name in ["old.tmp", "new.tmp", "busy/inner.tmp"] { sandbox.write(&format!("Local/Temp/{name}"), &"x".repeat(10_000)) }
    let age = |path: &str| {
        let path = sandbox.0.join("Local/Temp").join(path);
        // Setting the date of a folder needs a handle Windows only gives for files, so that part runs elsewhere.
        if path.is_file() || cfg!(unix) { File::options().read(true).write(path.is_file()).open(path).unwrap().set_modified(old).unwrap() }
    };
    age("old.tmp");
    // An old folder with something new in it is still in use.
    age("busy");
    assert!(matches!(clean(find("temp").unwrap(), &places(&sandbox)), Outcome::Done { note: None, .. }));
    let exists = |name: &str| sandbox.0.join("Local/Temp").join(name).exists();
    assert!(!exists("old.tmp") && exists("new.tmp") && exists("busy/inner.tmp"));
}

#[test]
fn refuses_a_cache_folder_that_leads_somewhere_else() {
    let sandbox = Sandbox::new();
    sandbox.write("precious/keep.txt", "x");
    std::fs::create_dir_all(sandbox.path(NPM)).unwrap();
    // Put together from its parts, because mklink takes a '/' in a path for one of its options.
    let (link, target) = (sandbox.path(NPM).join("_cacache").components().collect::<std::path::PathBuf>(), sandbox.0.join("precious"));
    #[cfg(unix)]
    std::os::unix::fs::symlink(target, link).unwrap();
    #[cfg(windows)]
    assert!(std::process::Command::new("cmd").args(["/C", "mklink", "/J"]).arg(link).arg(target).output().unwrap().status.success());
    assert_eq!(clean(find("npm").unwrap(), &places(&sandbox)), Outcome::Skipped { reason: Reason::InUseOrEmpty });
    assert!(sandbox.0.join("precious/keep.txt").exists());
}

#[test]
fn lists_what_a_cache_would_lose() {
    let sandbox = Sandbox::new();
    sandbox.write(&format!("{NPM}/_cacache/index/a"), &"x".repeat(20_000));
    sandbox.write(&format!("{NPM}/_cacache/content/b"), &"x".repeat(200_000));
    sandbox.write(&format!("{NPM}/settings"), "x");
    let found = find("npm").unwrap().entries(&places(&sandbox), &[]);
    assert_eq!(found.iter().map(|entry| entry.name.as_str()).collect::<Vec<_>>(), ["content", "index"]);
    assert!(found[0].bytes >= 200_000);
}

#[test]
fn only_known_caches_can_be_named() {
    assert!(find("../..").is_none() && find("").is_none());
}

/// A squash merge leaves no trace in git: only GitHub knows the work is in main.
#[test]
fn removes_a_squash_merged_task_but_keeps_its_branch() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    sandbox.commit("fix", "b.txt");
    let mut task = inspect_repo(&repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap();
    assert_eq!(task.category(now()), WorkCategory::Active);
    assert_eq!(remove_worktree(&task), CHANGED);

    let pull = PullRequest {
        number: 7, url: "https://github.com/a/b/pull/7".into(), state: PullState::Merged, is_approved: true, changes_requested: false,
        has_failed_checks: false, head: task.worktree.head.clone(), base: "main".into(), is_in_main: true,
    };
    // Merged into another task's branch, or one more commit here after the merge: it exists nowhere else.
    for other in [PullRequest { is_in_main: false, ..pull.clone() }, PullRequest { head: "0000".into(), ..pull.clone() }] {
        let task = WorkItem { pull_request: Some(other), ..task.clone() };
        assert_eq!(task.category(now()), WorkCategory::Active);
        assert_eq!(remove_worktree(&task), CHANGED);
    }

    task.pull_request = Some(pull);
    assert_eq!(task.category(now()), WorkCategory::Done);
    sandbox.write("fix/draft.txt", "x");
    assert_eq!(remove_worktree(&task), CHANGED);
    std::fs::remove_file(sandbox.path("fix/draft.txt")).unwrap();

    assert!(matches!(remove_worktree(&task), Outcome::Done { note: Some(Note::BranchKept), .. }));
    assert!(!sandbox.path("fix").exists());
    assert!(prune_core::shell::git_succeeds(&["rev-parse", "--verify", "--quiet", "fix"], &repo));
}

fn plain(sandbox: &Sandbox, name: &str) -> FolderWork {
    let places = ["Desktop", "Documents"].map(|name| Place { path: sandbox.path(name), counts_loose: true });
    recent(&places, &[], now()).into_iter().find(|work| work.path.file_name().unwrap() == name).unwrap()
}

#[test]
fn removes_a_folder_only_as_it_was_seen() {
    let sandbox = Sandbox::new();
    sandbox.write("Documents/Thesis/one.txt", "x");
    let seen = plain(&sandbox, "Thesis");
    sandbox.write("Documents/Thesis/two.txt", &"x".repeat(50_000));
    assert_eq!(remove_folder(&seen, Way::Permanent), CHANGED);
    assert!(sandbox.path("Documents/Thesis/two.txt").exists());

    let now = plain(&sandbox, "Thesis");
    assert!(matches!(remove_folder(&now, Way::Permanent), Outcome::Done { note: None, .. }));
    assert!(!sandbox.path("Documents/Thesis").exists() && sandbox.path("Documents").exists());
    assert_eq!(remove_folder(&now, Way::Permanent), Outcome::Skipped { reason: Reason::AlreadyGone });
}

#[test]
fn loose_files_go_but_folders_next_to_them_stay() {
    let sandbox = Sandbox::new();
    for file in ["a.txt", "b.txt", ".hidden", "Photos/c.txt"] { sandbox.write(&format!("Desktop/{file}"), "x") }
    let loose = plain(&sandbox, "Desktop");
    assert!(loose.is_loose);
    assert!(matches!(remove_folder(&loose, Way::Permanent), Outcome::Done { note: None, .. }));
    assert!(!sandbox.path("Desktop/a.txt").exists() && !sandbox.path("Desktop/b.txt").exists());
    assert!(sandbox.path("Desktop/.hidden").exists() && sandbox.path("Desktop/Photos/c.txt").exists());
}

#[test]
fn keeps_a_folder_with_a_git_project_inside() {
    let sandbox = Sandbox::new();
    sandbox.write("Documents/Mix/note.txt", "x");
    let mix = plain(&sandbox, "Mix");
    sandbox.git("Documents", &["init", "-q", "Mix/node_modules/deep/code"]);
    let mix = again(&mix, now()).unwrap();
    assert_eq!(remove_folder(&mix, Way::Permanent), Outcome::Skipped { reason: Reason::OffLimits });
    assert!(sandbox.path("Documents/Mix/note.txt").exists());
}

#[cfg(any(windows, target_os = "linux"))]
#[test]
fn moves_a_folder_to_the_recycle_bin_unless_a_file_is_open() {
    let sandbox = Sandbox::new();
    sandbox.write("Documents/Thesis/one.txt", "x");
    let seen = plain(&sandbox, "Thesis");
    let open = File::open(sandbox.path("Documents/Thesis/one.txt")).unwrap();
    assert_eq!(remove_folder(&seen, Way::RecycleBin), Outcome::Skipped { reason: Reason::FilesOpen });
    drop(open);
    assert!(matches!(remove_folder(&seen, Way::RecycleBin), Outcome::Done { note: None, .. }));
    assert!(!sandbox.path("Documents/Thesis").exists());
}

/// An npm that is at work holds its files open. Linux would let them go anyway.
#[cfg(target_os = "linux")]
#[test]
fn leaves_the_part_of_a_cache_that_is_open() {
    let sandbox = Sandbox::new();
    for file in ["busy/a", "idle/b"] { sandbox.write(&format!("{NPM}/_cacache/{file}"), &"x".repeat(50_000)) }
    let open = File::open(sandbox.path(NPM).join("_cacache/busy/a")).unwrap();
    assert!(matches!(clean(find("npm").unwrap(), &places(&sandbox)), Outcome::Done { note: Some(Note::EntriesKept { count: 1 }), .. }));
    assert!(sandbox.path(NPM).join("_cacache/busy/a").exists() && !sandbox.path(NPM).join("_cacache/idle").exists());
    drop(open);
}
