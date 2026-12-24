//! Against real git, in folders made for the test. Only reads.

mod common;

use common::Sandbox;
use prune_core::branches;
use prune_core::history::{self, commit_graph, CommitFile, DiffKind, DiffLine, RefKind};
use prune_core::web_page::WebPage;
use prune_core::working_copy::{self, parse_status, ChangedKind};
use std::path::{Path, PathBuf};
use std::process::Command;

/// "app" is cloned from "server.git"; "friend" is somebody else's clone.
fn clone(sandbox: &Sandbox) -> PathBuf {
    std::fs::create_dir_all(sandbox.path("seed")).unwrap();
    sandbox.git("seed", &["init", "-q", "-b", "main"]);
    sandbox.write("seed/a.txt", "one\n");
    sandbox.write("seed/b.txt", "one\n");
    sandbox.write("seed/gone.txt", "bye\n");
    sandbox.git("seed", &["add", "."]);
    sandbox.git("seed", &["commit", "-q", "-m", "First"]);
    sandbox.git("", &["clone", "-q", "--bare", "seed", "server.git"]);
    for name in ["app", "friend"] {
        sandbox.git("", &["clone", "-q", "server.git", name]);
        for (key, value) in
            [("user.name", "Test"), ("user.email", "test@example.com"), ("commit.gpgsign", "false"), ("gc.auto", "0"), ("maintenance.auto", "false")]
        {
            sandbox.git(name, &["config", key, value]);
        }
    }
    sandbox.path("app")
}

/// A commit whose date is known, so the order of the branch list can be checked to the second.
fn commit_at(sandbox: &Sandbox, folder: &str, file: &str, date: &str) {
    sandbox.write(&format!("{folder}/{file}"), file);
    sandbox.git(folder, &["add", "."]);
    let settings = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"];
    let when = format!("{date} +0000");
    let output = Command::new("git")
        .args(settings)
        .args(["commit", "-q", "-m", file])
        .current_dir(sandbox.path(folder))
        .env("GIT_COMMITTER_DATE", &when)
        .env("GIT_AUTHOR_DATE", &when)
        .output()
        .unwrap();
    assert!(output.status.success(), "{}", String::from_utf8_lossy(&output.stderr));
}

fn lanes(entries: &[(&str, &[&str])]) -> Vec<(String, Vec<String>)> {
    entries.iter().map(|(hash, parents)| (hash.to_string(), parents.iter().map(|parent| parent.to_string()).collect())).collect()
}

#[test]
fn draws_a_branch_that_was_merged() {
    // merge ─ main2 ─ base, with "side" between merge and base.
    let rows = commit_graph::rows(&lanes(&[("merge", &["main2", "side"]), ("side", &["base"]), ("main2", &["base"]), ("base", &[])]));
    assert_eq!(
        rows,
        [
            commit_graph::Row { lane: 0, incoming: vec![], passing: vec![], outgoing: vec![0, 1] },
            commit_graph::Row { lane: 1, incoming: vec![1], passing: vec![0], outgoing: vec![1] },
            commit_graph::Row { lane: 0, incoming: vec![0], passing: vec![1], outgoing: vec![0] },
            commit_graph::Row { lane: 0, incoming: vec![0, 1], passing: vec![], outgoing: vec![] },
        ]
    );
}

#[test]
fn reads_history_of_every_branch() {
    let sandbox = Sandbox::new();
    std::fs::create_dir_all(sandbox.path("app")).unwrap();
    sandbox.git("app", &["init", "-q", "-b", "main"]);
    assert_eq!(history::commits(&sandbox.path("app"), 10), Some(vec![]));

    sandbox.write("app/[id].txt", "one\ntwo\nthree\n");
    sandbox.git("app", &["add", "."]);
    sandbox.git("app", &["commit", "-q", "-m", "First"]);
    sandbox.git("app", &["switch", "-q", "-c", "feat/side"]);
    sandbox.git("app", &["mv", "[id].txt", "new name.txt"]);
    sandbox.write("app/new name.txt", "one\n2\nthree\n");
    std::fs::write(sandbox.path("app/icon.bin"), [0u8, 1, 2, 0]).unwrap();
    sandbox.git("app", &["add", "."]);
    sandbox.git("app", &["commit", "-q", "-m", "Rename it\n\nBecause the old name\nwas unclear."]);
    sandbox.git("app", &["switch", "-q", "main"]);
    sandbox.git("app", &["merge", "-q", "--no-ff", "-m", "Merge side", "feat/side"]);
    sandbox.git("app", &["tag", "v1"]);

    let repo = sandbox.path("app");
    let log = history::commits(&repo, 10).unwrap();
    assert_eq!(log.iter().map(|commit| commit.subject.as_str()).collect::<Vec<_>>(), ["Merge side", "Rename it", "First"]);
    let mut merge_refs = log[0].refs.clone();
    merge_refs.sort_by(|a, b| a.name.cmp(&b.name));
    assert_eq!(merge_refs, [history::CommitRef { name: "main".into(), kind: RefKind::Branch },
                            history::CommitRef { name: "v1".into(), kind: RefKind::Tag }]);
    assert_eq!(log[1].refs, [history::CommitRef { name: "feat/side".into(), kind: RefKind::Branch }]);
    assert_eq!(history::commits(&repo, 2).unwrap().len(), 2);

    let details = history::details(&log[1].hash, &repo).unwrap();
    assert_eq!(details.subject, "Rename it");
    assert_eq!(details.body, "Because the old name\nwas unclear.");
    assert_eq!(details.author, "Test");
    assert_eq!(details.page, None);
    assert!(!details.is_merge);
    let renamed = details.files.iter().find(|file| file.path == "new name.txt").unwrap();
    assert_eq!(renamed, &CommitFile { path: "new name.txt".into(), old_path: Some("[id].txt".into()), added: Some(1), removed: Some(1) });
    assert_eq!(
        history::diff(renamed, &log[1].hash, &repo),
        Some(vec![
            DiffLine { kind: DiffKind::Same, text: "one".into() },
            DiffLine { kind: DiffKind::Removed, text: "two".into() },
            DiffLine { kind: DiffKind::Added, text: "2".into() },
            DiffLine { kind: DiffKind::Same, text: "three".into() },
        ])
    );
    let binary = details.files.iter().find(|file| file.path == "icon.bin").unwrap();
    assert_eq!(binary.added, None);
    assert_eq!(history::diff(binary, &log[1].hash, &repo), Some(vec![]));

    // A merge shows what it brought in.
    let merge = history::details(&log[0].hash, &repo).unwrap();
    assert!(merge.is_merge);
    assert_eq!(merge.files.len(), 2);
}

#[test]
fn holds_branches_against_the_main_one() {
    let sandbox = Sandbox::new();
    std::fs::create_dir_all(sandbox.path("app")).unwrap();
    let repo = sandbox.path("app");
    let git = |arguments: &[&str]| sandbox.git("app", arguments);
    git(&["init", "-q", "-b", "main"]);
    assert_eq!(history::lines(&repo), Some(vec![]));
    sandbox.commit("app", "first");
    git(&["switch", "-q", "-c", "done"]);
    sandbox.commit("app", "done");
    git(&["switch", "-q", "main"]);
    git(&["merge", "-q", "--no-ff", "-m", "Merge done", "done"]);
    assert!(history::unpushed(&repo).is_empty());
    sandbox.git("", &["init", "-q", "--bare", "server"]);
    git(&["remote", "add", "origin", sandbox.path("server").to_str().unwrap()]);
    assert_eq!(history::unpushed(&repo).len(), 3);
    git(&["push", "-q", "origin", "main"]);
    git(&["switch", "-q", "-c", "feat/side"]);
    sandbox.commit("app", "one");
    git(&["push", "-q", "origin", "feat/side"]);
    sandbox.write("app/extra", "x");
    sandbox.commit("app", "two");
    // Bringing main in must not count main's commits as the branch's own.
    git(&["switch", "-q", "main"]);
    sandbox.commit("app", "later");
    git(&["switch", "-q", "feat/side"]);
    git(&["merge", "-q", "--no-ff", "-m", "Merge main", "main"]);

    let lines = history::lines(&repo).unwrap();
    let mut ahead: Vec<_> = lines.iter().map(|line| (line.branch.name.as_str(), line.ahead, line.is_main)).collect();
    ahead.sort();
    assert_eq!(ahead, [("done", 0, false), ("feat/side", 3, false), ("main", 0, true)]);

    let tip = |name: &str| lines.iter().find(|line| line.branch.name == name).unwrap().tip.clone();
    let subjects = |commits: &[history::Commit]| commits.iter().map(|commit| commit.subject.clone()).collect::<Vec<_>>();
    let side = history::branch_commits(&tip("feat/side"), true, &repo, 10).unwrap();
    assert_eq!(subjects(&side.own), ["Merge main", "two", "one"]);
    assert_eq!(side.own.iter().map(|commit| commit.file_count).collect::<Vec<_>>(), [None, Some(2), Some(1)]);
    // A branch made from this one has its commits too, and what main has is on main.
    git(&["branch", "next"]);
    assert_eq!(history::details(&side.own[2].hash, &repo).unwrap().branches, ["feat/side", "next"]);
    let start = side.start.unwrap();
    assert_eq!(start.subject, "later");
    assert_eq!(history::details(&start.hash, &repo).unwrap().branches, ["main"]);
    git(&["branch", "-D", "next"]);
    // The main line keeps a merge as one entry.
    let main = history::branch_commits(&tip("main"), false, &repo, 10).unwrap();
    assert_eq!(subjects(&main.own), ["later", "Merge done", "first"]);
    assert_eq!(main.start, None);
    // "later" sits on main only on this PC.
    assert_eq!(history::unpushed(&repo).len(), 3);
}

#[test]
fn finds_the_commit_page() {
    let page = |remote: &str| WebPage::new(remote).map(|page| page.commit("abc"));
    assert_eq!(page("https://github.com/a/b.git").as_deref(), Some("https://github.com/a/b/commit/abc"));
    assert_eq!(page("https://me:secret@github.com/a/b").as_deref(), Some("https://github.com/a/b/commit/abc"));
    assert_eq!(page("git@github.com-work:a/b.git").as_deref(), Some("https://github.com/a/b/commit/abc"));
    assert_eq!(page("git@gitlab.com:group/sub/b.git").as_deref(), Some("https://gitlab.com/group/sub/b/-/commit/abc"));
    assert_eq!(page("ssh://git@gitlab.example.com:2222/a/b.git").as_deref(), Some("https://gitlab.example.com/a/b/-/commit/abc"));
    assert_eq!(page("/Volumes/Backup/b.git"), None);
}

#[test]
fn reads_renames_in_status() {
    let files = parse_status("R  new.swift\0old.swift\0 M b.swift\0?? c d.txt\0");
    assert_eq!(files.iter().map(|file| file.path.as_str()).collect::<Vec<_>>(), ["new.swift", "b.swift", "c d.txt"]);
    assert_eq!(files.iter().map(|file| file.kind).collect::<Vec<_>>(), [ChangedKind::Changed, ChangedKind::Changed, ChangedKind::Added]);
}

#[test]
fn reads_a_working_copy() {
    let sandbox = Sandbox::new();
    let app = clone(&sandbox);
    sandbox.write("app/a.txt", "two\n");
    sandbox.write("app/b.txt", "two\n");
    sandbox.git("app", &["add", "b.txt"]);
    sandbox.write("app/[new].txt", "new\n");
    sandbox.write("app/n.txt", "not this one\n");
    sandbox.write("app/.env", "TOKEN=x\n");
    std::fs::remove_file(app.join("gone.txt")).unwrap();

    let copy = working_copy::read(&app).unwrap();
    let mut paths: Vec<&str> = copy.files.iter().map(|file| file.path.as_str()).collect();
    paths.sort_unstable();
    assert_eq!(paths, [".env", "[new].txt", "a.txt", "b.txt", "gone.txt", "n.txt"]);
    assert_eq!(copy.files.iter().filter(|file| file.may_hold_secrets()).map(|file| file.path.as_str()).collect::<Vec<_>>(), [".env"]);
    assert_eq!(copy.author.as_deref(), Some("Test <test@example.com>"));
    assert_eq!(copy.ahead, 0);
    assert!(copy.is_published);
    assert!(!copy.is_unfinished);
    assert_eq!(copy.head.len(), 40);

    let new = copy.files.iter().find(|file| file.path == "[new].txt").unwrap();
    assert_eq!(working_copy::diff(new, &app), Some(vec![DiffLine { kind: DiffKind::Added, text: "new".into() }]));
    let changed = copy.files.iter().find(|file| file.path == "b.txt").unwrap();
    assert_eq!(
        working_copy::diff(changed, &app),
        Some(vec![DiffLine { kind: DiffKind::Removed, text: "one".into() }, DiffLine { kind: DiffKind::Added, text: "two".into() }])
    );
}

#[test]
fn counts_a_task_ahead_on_its_own_branch() {
    let sandbox = Sandbox::new();
    clone(&sandbox);
    // Made from origin/main, so git lets the new branch follow main.
    sandbox.git("app", &["worktree", "add", "-q", "-b", "fix/total", "../task", "origin/main"]);
    sandbox.commit("task", "c.txt");
    let task = sandbox.path("task");

    let copy = working_copy::read(&task).unwrap();
    assert_eq!(copy.ahead, 1);
    assert!(!copy.is_published);
    assert_eq!(copy.main_branch.as_deref(), Some("main"));
    assert_eq!(copy.remote.as_deref(), Some("origin"));
    assert_eq!(copy.branch.as_deref(), Some("fix/total"));

    sandbox.git("task", &["push", "-q", "origin", "fix/total"]);
    let after = working_copy::read(&task).unwrap();
    assert_eq!(after.ahead, 0);
    assert!(after.is_published);
}

#[test]
fn stops_during_an_unfinished_merge() {
    let sandbox = Sandbox::new();
    let app = clone(&sandbox);
    sandbox.git("app", &["switch", "-q", "-c", "side"]);
    sandbox.write("app/a.txt", "side\n");
    sandbox.git("app", &["commit", "-q", "-am", "side"]);
    sandbox.git("app", &["switch", "-q", "main"]);
    sandbox.write("app/a.txt", "main\n");
    sandbox.git("app", &["commit", "-q", "-am", "main"]);
    sandbox.git_may_fail("app", &["merge", "side"]);

    let copy = working_copy::read(&app).unwrap();
    assert!(copy.is_unfinished);
    assert_eq!(copy.files.len(), 1);
}

#[test]
fn builds_the_request_page() {
    let page = |remote: &str| WebPage::new(remote).map(|page| page.new_request("fix/a#1", "main"));
    assert_eq!(page("git@github.com:a/b.git").as_deref(), Some("https://github.com/a/b/compare/main...fix/a%231?expand=1"));
    assert!(page("https://gitlab.com/g/b.git").unwrap().starts_with("https://gitlab.com/g/b/-/merge_requests/new?merge_request"));
    assert_eq!(page("/Volumes/Backup/b.git"), None);
}

#[test]
fn lists_every_branch_newest_first() {
    let sandbox = Sandbox::new();
    let app = clone(&sandbox);
    // Only on the server: friend pushed it.
    sandbox.git("friend", &["switch", "-q", "-c", "share"]);
    sandbox.commit("friend", "share.txt");
    sandbox.git("friend", &["push", "-q", "origin", "share"]);
    // Has a slash, and a commit of its own.
    sandbox.git("app", &["switch", "-q", "-c", "fix/total"]);
    sandbox.commit("app", "total.txt");
    sandbox.git("app", &["switch", "-q", "main"]);
    // Open in a second worktree, which git will not hand out twice.
    sandbox.git("app", &["worktree", "add", "-q", "-b", "parked", "../parked"]);
    // Old work, so it belongs at the end.
    sandbox.git("app", &["switch", "-q", "-c", "old"]);
    commit_at(&sandbox, "app", "old.txt", "2020-01-01T00:00:00");
    sandbox.git("app", &["switch", "-q", "main"]);
    sandbox.git("app", &["fetch", "-q"]);

    let list = branches::branches(&app).unwrap();
    let mut names: Vec<&str> = list.iter().map(|branch| branch.name.as_str()).collect();
    names.sort_unstable();
    assert_eq!(names, ["fix/total", "main", "old", "parked", "share"]);
    assert_eq!(list.last().unwrap().name, "old");
    assert_eq!(list.iter().filter(|branch| branch.name == "main").count(), 1);
    assert_eq!(list.iter().find(|branch| branch.name == "main").unwrap().remote, None);
    // origin/HEAD is another name for origin/main, not a branch of its own.
    assert!(!list.iter().any(|branch| branch.name == "HEAD"));
    let share = list.iter().find(|branch| branch.name == "share").unwrap();
    assert_eq!(share.remote.as_deref(), Some("origin"));
    assert_eq!(share.folder, None);
    let parked = list.iter().find(|branch| branch.name == "parked").unwrap();
    // git speaks the real path, which on a Mac may start with /private, so compare the end of it.
    let folder = parked.folder.as_deref().and_then(|folder| Path::new(folder).file_name()).map(|name| name.to_string_lossy().into_owned());
    assert_eq!(folder.as_deref(), Some("parked"));
    assert_ne!(parked.folder.as_deref(), app.to_str());
}

#[test]
fn makes_a_branch_name_out_of_what_the_user_typed() {
    assert_eq!(branches::name("Fix the total"), "fix-the-total");
    assert_eq!(branches::name("  Feat/New  Page! "), "feat/new-page");
    assert_eq!(branches::name("--"), "");
    assert_eq!(branches::name("a..b"), "a.b");
}

#[test]
fn reads_a_head_on_no_branch() {
    let sandbox = Sandbox::new();
    let app = clone(&sandbox);
    sandbox.git("app", &["switch", "-q", "--detach"]);
    sandbox.commit("app", "here.txt");

    let copy = working_copy::read(&app).unwrap();
    assert_eq!(copy.branch, None);
    assert_eq!(copy.request_page, None);
}

#[test]
fn reads_the_first_branch_of_a_new_project() {
    let sandbox = Sandbox::new();
    std::fs::create_dir_all(sandbox.path("fresh")).unwrap();
    sandbox.git("fresh", &["init", "-q", "-b", "main"]);

    let copy = working_copy::read(&sandbox.path("fresh")).unwrap();
    assert!(copy.head.is_empty());
    assert_eq!(copy.branch.as_deref(), Some("main"));
}
