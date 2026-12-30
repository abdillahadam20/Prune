//! Against real git, in folders made for the test.

mod common;

use common::Sandbox;
use prune_core::folder_size::FolderSize;
use prune_core::pull_requests::{PullRequest, PullState};
use prune_core::work::{inspect_repo, now, parse, scan, CommitHolder, WorkCategory, WorkState};
use std::path::{Path, PathBuf};

fn state(repo: &Path) -> (WorkState, WorkCategory) {
    let item = inspect_repo(repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap();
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
fn an_empty_task_is_worth_a_look_after_some_days() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    let item = inspect_repo(&repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap();
    let made = item.created_at.unwrap();
    let day = 24 * 3600;
    assert_eq!([1, 6].map(|days| item.category(made + days * day)), [WorkCategory::Active, WorkCategory::NeedsCheck]);
    for files in [Some(1), None] {
        let mut busy = item.clone();
        busy.uncommitted_files = files;
        assert_eq!(busy.category(made + 6 * day), WorkCategory::Active);
    }
}

#[test]
fn knows_when_main_already_has_the_changes() {
    let sandbox = Sandbox::new();
    let repo = sandbox.repo();
    // The same work came into main another way, and main went on after that.
    for text in ["two\n", "three\n"] {
        sandbox.write("app/page.txt", text);
        sandbox.write("app/new [1].txt", text);
        sandbox.git("app", &["add", "."]);
        sandbox.git("app", &["commit", "-qm", "more"]);
    }
    let item = || inspect_repo(&repo, &[]).into_iter().find(|item| !item.worktree.is_main).unwrap();
    assert!(!item().has_only_main_files);
    sandbox.write("fix/page.txt", "two\n");
    sandbox.write("fix/new [1].txt", "two\n");
    let found = item();
    // Never "done": only the user ticks these.
    assert!(found.has_only_main_files && found.uncommitted_files == Some(2) && found.category(now()) == WorkCategory::NeedsCheck);
    // One of them exists only here, or sits under another name.
    sandbox.write("fix/new [1].txt", "mine\n");
    assert!(!item().has_only_main_files);
    std::fs::remove_file(sandbox.0.join("fix/new [1].txt")).unwrap();
    assert!(item().has_only_main_files);
    sandbox.write("fix/other.txt", "two\n");
    assert!(!item().has_only_main_files);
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
    let list = parse("worktree C:/Work/app\r\nHEAD 1111111111111111111111111111111111111111\r\nbranch refs/heads/main\r\n\r\nworktree C:/Work/my fix\r\nHEAD 2222222222222222222222222222222222222222\r\nbranch refs/heads/feat/one\r\nlocked\r\n\r\n");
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
    use std::process::Command;

    let sandbox = Sandbox::new();
    sandbox.write("real/big.txt", &"x".repeat(1_000_000));
    std::fs::create_dir_all(sandbox.0.join("box")).unwrap();
    let made = Command::new("cmd").args(["/C", "mklink", "/J"]).arg(sandbox.0.join("box").join("link")).arg(sandbox.0.join("real")).output().unwrap();
    assert!(made.status.success());
    assert!(FolderSize::measure(&sandbox.0.join("box")).total() < 100_000);
}

#[test]
fn tells_who_else_holds_work_without_a_branch() {
    let box_ = Sandbox::new();
    let app = box_.repo();
    box_.git("app", &["worktree", "add", "-q", "--detach", "../look"]);
    box_.commit("fix", "one");
    box_.git("app", &["worktree", "add", "-q", "--detach", "../qa", "fix"]);
    box_.git("app", &["worktree", "add", "-q", "--detach", "../alone"]);
    box_.commit("alone", "two");
    let items = inspect_repo(&app, &[]);
    let of = |name: &str| items.iter().find(|item| item.worktree.path.ends_with(name)).unwrap().clone();

    assert_eq!((of("look").holder, of("look").category(now())), (Some(CommitHolder::Main("main".into())), WorkCategory::NeedsCheck));
    assert_eq!((of("alone").holder, of("alone").category(now())), (None, WorkCategory::Active));
    assert_eq!(of("fix").holder, None);
    let mut copy = of("qa");
    assert_eq!((copy.holder.clone(), copy.category(now())), (Some(CommitHolder::Branch("fix".into())), WorkCategory::Active));
    assert_eq!(copy.branch_on_github().map(String::as_str), Some("fix"));
    // GitHub merged the branch: the copy is no longer in progress, and never ticked by Prune.
    copy.pull_request = Some(PullRequest { number: 84, url: String::new(), state: PullState::Merged, is_approved: true, changes_requested: false,
        has_failed_checks: false, head: copy.worktree.head.clone(), base: "main".into(), is_in_main: true });
    assert_eq!(copy.category(now()), WorkCategory::NeedsCheck);
}

#[test]
fn tells_a_project_that_stayed_on_a_merged_branch() {
    let box_ = Sandbox::new();
    let app = box_.repo();
    let project = || inspect_repo(&app, &[]).remove(0);
    assert_eq!(project().branch_to_return_to(), None);
    box_.git("app", &["switch", "-q", "-c", "feat/size"]);
    box_.commit("app", "size");
    let mut item = project();
    assert_eq!((item.own_branch.clone(), item.branch_to_return_to()), (Some(WorkState::Unmerged { ahead: Some(1) }), None));
    // GitHub merged it, and git here does not know yet.
    item.pull_request = Some(PullRequest { number: 7, url: String::new(), state: PullState::Merged, is_approved: true, changes_requested: false,
        has_failed_checks: false, head: item.worktree.head.clone(), base: "main".into(), is_in_main: true });
    assert_eq!((item.branch_to_return_to(), item.can_be_removed(), item.category(now())), (Some("main"), false, WorkCategory::Active));
    box_.git("app", &["branch", "-f", "main", "feat/size"]);
    assert_eq!(project().branch_to_return_to(), Some("main"));
    // Merged often, never finished.
    box_.git("app", &["branch", "-m", "develop"]);
    assert_eq!(project().branch_to_return_to(), None);
}
