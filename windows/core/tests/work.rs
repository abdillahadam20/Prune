//! Against real git, in folders made for the test.

use prune_core::folder_size::FolderSize;
use prune_core::work::{inspect_repo, now, parse, scan, WorkCategory, WorkState};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicU32, Ordering};

struct Sandbox(PathBuf);

impl Sandbox {
    fn new() -> Sandbox {
        static NEXT: AtomicU32 = AtomicU32::new(0);
        let root = std::env::temp_dir().join(format!("prune-test-{}-{}", std::process::id(), NEXT.fetch_add(1, Ordering::Relaxed)));
        std::fs::create_dir_all(&root).unwrap();
        Sandbox(root)
    }

    fn write(&self, path: &str, text: &str) {
        let path = self.0.join(path);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(path, text).unwrap();
    }

    fn git(&self, folder: &str, arguments: &[&str]) {
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.autocrlf=false",
                        "-c", "maintenance.auto=false", "-c", "gc.auto=0"];
        let output = Command::new("git").args(identity).args(arguments).current_dir(self.0.join(folder)).output().unwrap();
        assert!(output.status.success(), "{arguments:?}: {}", String::from_utf8_lossy(&output.stderr));
    }

    /// A repo with one commit, and a worktree next to it on its own branch.
    fn repo(&self) -> PathBuf {
        std::fs::create_dir_all(self.0.join("app")).unwrap();
        self.git("app", &["init", "-q", "-b", "main"]);
        self.write("app/.gitignore", ".env\nnode_modules\n");
        self.git("app", &["add", "."]);
        self.git("app", &["commit", "-qm", "first"]);
        self.git("app", &["worktree", "add", "-q", "-b", "fix", "../fix"]);
        self.0.join("app")
    }

    fn commit(&self, folder: &str, file: &str) {
        self.write(&format!("{folder}/{file}"), file);
        self.git(folder, &["add", "."]);
        self.git(folder, &["commit", "-qm", file]);
    }
}

impl Drop for Sandbox {
    fn drop(&mut self) { let _ = std::fs::remove_dir_all(&self.0); }
}

fn state(repo: &Path) -> (WorkState, WorkCategory) {
    let item = inspect_repo(repo).into_iter().find(|item| !item.worktree.is_main).unwrap();
    (item.state.clone(), item.category(now()))
}

#[test]
fn follows_a_branch_from_new_to_merged() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    assert_eq!(state(&repo), (WorkState::NoCommits, WorkCategory::Active));
    sandbox.commit("fix", "a.txt");
    assert_eq!(state(&repo), (WorkState::Unmerged { ahead: Some(1) }, WorkCategory::Active));
    sandbox.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "fix"]);
    assert_eq!(state(&repo), (WorkState::Merged { into: "main".into() }, WorkCategory::Done));
}

#[test]
fn merged_work_is_not_done_while_something_would_be_lost() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    sandbox.commit("fix", "a.txt");
    sandbox.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "fix"]);
    // What an install brings back does not count.
    sandbox.write("fix/node_modules/x/index.js", "x");
    assert_eq!(state(&repo).1, WorkCategory::Done);
    sandbox.write("fix/.env", "KEY=1");
    assert_eq!(state(&repo).1, WorkCategory::NeedsCheck);
    // The same file in the repo's own folder: nothing is lost.
    sandbox.write("app/.env", "KEY=1");
    assert_eq!(state(&repo).1, WorkCategory::Done);
    sandbox.write("fix/new.txt", "x");
    assert_eq!(state(&repo).1, WorkCategory::NeedsCheck);
}

#[test]
fn a_locked_worktree_is_never_done() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    sandbox.commit("fix", "a.txt");
    sandbox.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "fix"]);
    sandbox.git("app", &["worktree", "lock", "../fix"]);
    assert_eq!(state(&repo).1, WorkCategory::NeedsCheck);
}

#[test]
fn finds_projects_but_not_the_ones_inside_dependencies() {
    let sandbox = Sandbox::new();
    sandbox.repo();
    for folder in ["code/shop", "code/shop/node_modules/lib", "AppData/tool"] {
        std::fs::create_dir_all(sandbox.0.join(folder)).unwrap();
        sandbox.git(folder, &["init", "-q", "-b", "main"]);
    }
    // The same folder twice must not list its projects twice.
    let found = scan(&[sandbox.0.clone(), sandbox.0.join("code")]);
    let names: Vec<_> = found.repos.iter().map(|repo| repo.file_name().unwrap().to_string_lossy().into_owned()).collect();
    assert_eq!(names, ["app", "shop"]);
    // The repo's own folder and its worktree, plus the shop.
    assert_eq!(found.items.len(), 3);
}

#[test]
fn reads_what_git_for_windows_prints() {
    let list = parse("worktree C:/Work/app\r\nHEAD abc\r\nbranch refs/heads/main\r\n\r\nworktree C:/Work/my fix\r\nHEAD def\r\nbranch refs/heads/feat/one\r\nlocked\r\n\r\n");
    assert_eq!(list.len(), 2);
    assert!(list[0].is_main && !list[1].is_main && list[1].is_locked);
    assert_eq!(list[1].path, PathBuf::from("C:/Work/my fix"));
    assert_eq!(list[1].branch.as_deref(), Some("feat/one"));
}

#[test]
fn counts_hard_links_once_and_only_frees_files_linked_nowhere_else() {
    let sandbox = Sandbox::new();
    let text = "x".repeat(1_000_000);
    sandbox.write("node_modules/a/own.txt", &text);
    sandbox.write("node_modules/a/shared.txt", &text);
    std::fs::create_dir_all(sandbox.0.join("node_modules/b")).unwrap();
    std::fs::hard_link(sandbox.0.join("node_modules/a/shared.txt"), sandbox.0.join("node_modules/b/shared.txt")).unwrap();
    let (a, b) = (FolderSize::measure(&sandbox.0.join("node_modules/a")), FolderSize::measure(&sandbox.0.join("node_modules/b")));
    assert!(a.total() >= 2_000_000);
    assert!(a.freeable() >= 1_000_000 && a.freeable() < 1_100_000);
    assert!(b.freeable() < 100_000);
    let mut both = a;
    both.add(b);
    assert!(both.total() < 2_200_000);
    assert_eq!(both.total(), both.freeable());
}

#[cfg(windows)]
#[test]
fn does_not_go_through_a_junction() {
    let sandbox = Sandbox::new();
    sandbox.write("real/big.txt", &"x".repeat(1_000_000));
    std::fs::create_dir_all(sandbox.0.join("box")).unwrap();
    let made = Command::new("cmd").args(["/C", "mklink", "/J"]).arg(sandbox.0.join("box").join("link")).arg(sandbox.0.join("real")).output().unwrap();
    assert!(made.status.success());
    assert!(FolderSize::measure(&sandbox.0.join("box")).total() < 100_000);
}
