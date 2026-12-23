//! Changes real projects, but only ones made for the test. "The server" is a folder too.

mod common;
use common::Sandbox;
use prune_core::branches::{branches, Branch};
use prune_core::git_writer::{clean, commit, create, push, switch_to, update, GitOutcome};
use prune_core::sign_in::{Need, Service, SignIn};
use prune_core::working_copy::{read, WorkingCopy};
use GitOutcome::{ChangedMeanwhile, Diverged, Done, Failed, ServerIsAhead, WouldLoseCommits};

/// "app" is cloned from "server.git"; "friend" is somebody else's clone.
fn cloned() -> Sandbox {
    let sandbox = Sandbox::new();
    for file in ["a.txt", "b.txt", "gone.txt"] { sandbox.write(&format!("seed/{file}"), "one\n") }
    sandbox.git("seed", &["init", "-q", "-b", "main"]);
    sandbox.git("seed", &["add", "."]);
    sandbox.git("seed", &["commit", "-qm", "First"]);
    sandbox.git("", &["clone", "-q", "--bare", "seed", "server.git"]);
    for name in ["app", "friend"] {
        sandbox.git("", &["clone", "-q", "server.git", name]);
        let hooks = sandbox.0.join(name).join(".git").join("hooks").to_string_lossy().replace('\\', "/");
        for (setting, value) in [("user.name", "Test"), ("user.email", "test@example.com"), ("commit.gpgsign", "false"), ("gc.auto", "0"),
                                 ("maintenance.auto", "false"), ("core.autocrlf", "false"), ("core.hooksPath", &hooks)] {
            sandbox.git(name, &["config", setting, value]);
        }
    }
    sandbox
}

fn says(sandbox: &Sandbox, folder: &str, arguments: &[&str]) -> String {
    prune_core::shell::git(arguments, &sandbox.0.join(folder)).unwrap_or_default().trim_end().to_string()
}
fn text(sandbox: &Sandbox, path: &str) -> String { std::fs::read_to_string(sandbox.0.join(path)).unwrap() }
fn copy(sandbox: &Sandbox, folder: &str) -> WorkingCopy { read(&sandbox.0.join(folder)).unwrap() }
fn branch(sandbox: &Sandbox, name: &str) -> Branch {
    branches(&sandbox.0.join("app")).unwrap().into_iter().find(|branch| branch.name == name).unwrap()
}
fn current(sandbox: &Sandbox) -> String { says(sandbox, "app", &["symbolic-ref", "--short", "HEAD"]) }

#[test]
fn commits_only_the_ticked_files() {
    let sandbox = cloned();
    sandbox.write("app/a.txt", "two\n");
    sandbox.write("app/b.txt", "two\n");
    sandbox.git("app", &["add", "b.txt"]);
    sandbox.write("app/[new].txt", "new\n");
    sandbox.write("app/n.txt", "not this one\n");
    std::fs::remove_file(sandbox.0.join("app/gone.txt")).unwrap();
    let seen = copy(&sandbox, "app");
    let ticked: Vec<_> = seen.files.iter().filter(|file| ["[new].txt", "a.txt", "gone.txt"].contains(&file.path.as_str())).cloned().collect();
    assert_eq!(commit(&ticked, "Second", "Why\n# not a comment", &seen), Done);
    assert_eq!(says(&sandbox, "app", &["show", "--format=", "--name-only"]).lines().collect::<Vec<_>>(), ["[new].txt", "a.txt", "gone.txt"]);
    assert_eq!(says(&sandbox, "app", &["log", "-1", "--format=%B"]).trim(), "Second\n\nWhy\n# not a comment");
    assert_eq!(says(&sandbox, "app", &["status", "--porcelain"]).lines().collect::<Vec<_>>(), ["M  b.txt", "?? n.txt"]);
    // The screen still shows the old state.
    assert_eq!(commit(&ticked, "Again", "", &seen), ChangedMeanwhile);
    // Without a file, git would take everything that is staged.
    assert_eq!(commit(&[], "Nothing", "", &copy(&sandbox, "app")), ChangedMeanwhile);
}

#[test]
fn a_refusing_hook_leaves_everything_as_it_was() {
    let sandbox = cloned();
    // Far more output than a pipe holds.
    sandbox.write("app/.git/hooks/pre-commit", "#!/bin/sh\nhead -c 300000 /dev/zero | tr '\\0' x >&2\necho 'lint failed' >&2\nexit 1\n");
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(sandbox.0.join("app/.git/hooks/pre-commit"), std::fs::Permissions::from_mode(0o755)).unwrap();
    }
    sandbox.write("app/n.txt", "x");
    let seen = copy(&sandbox, "app");
    let Failed { words } = commit(&seen.files, "No", "", &seen) else { panic!("committed") };
    assert!(words.ends_with("lint failed"));
    assert_eq!(says(&sandbox, "app", &["status", "--porcelain"]), "?? n.txt");
}

#[test]
fn pushes_a_task_to_its_own_branch() {
    let sandbox = cloned();
    // Made from origin/main, so git lets the new branch follow main.
    sandbox.git("app", &["worktree", "add", "-q", "-b", "fix/total", "../task", "origin/main"]);
    sandbox.commit("task", "c.txt");
    let main = says(&sandbox, "server.git", &["rev-parse", "main"]);
    let seen = copy(&sandbox, "task");
    assert_eq!(push(&seen), Done);
    assert_eq!(says(&sandbox, "server.git", &["rev-parse", "main"]), main);
    assert_eq!(says(&sandbox, "server.git", &["rev-parse", "fix/total"]), seen.head);
    let after = copy(&sandbox, "task");
    assert!(after.ahead == 0 && after.is_published);
}

#[test]
fn never_overwrites_what_others_pushed() {
    let sandbox = cloned();
    sandbox.commit("friend", "friend.txt");
    sandbox.git("friend", &["push", "-q"]);
    // Nothing of our own: the update just moves forward, and keeps the open change.
    sandbox.write("app/a.txt", "mine\n");
    assert_eq!(update(&copy(&sandbox, "app")), Done);
    assert!(sandbox.0.join("app/friend.txt").exists());
    assert_eq!(text(&sandbox, "app/a.txt"), "mine\n");

    sandbox.commit("friend", "friend2.txt");
    sandbox.git("friend", &["push", "-q"]);
    sandbox.commit("app", "own.txt");
    let seen = copy(&sandbox, "app");
    assert_eq!(push(&seen), ServerIsAhead);
    assert_eq!(update(&seen), Diverged);
    assert_eq!(says(&sandbox, "app", &["rev-parse", "HEAD"]), seen.head);
}

#[test]
fn stops_during_an_unfinished_merge() {
    let sandbox = cloned();
    sandbox.git("app", &["switch", "-q", "-c", "side"]);
    sandbox.write("app/a.txt", "side\n");
    sandbox.git("app", &["commit", "-qam", "side"]);
    sandbox.git("app", &["switch", "-q", "main"]);
    sandbox.write("app/a.txt", "main\n");
    sandbox.git("app", &["commit", "-qam", "main"]);
    sandbox.git_may_fail("app", &["merge", "side"]);
    let seen = copy(&sandbox, "app");
    assert!(seen.is_unfinished);
    assert_eq!(commit(&seen.files, "x", "", &seen), ChangedMeanwhile);
}

#[test]
fn switching_keeps_open_work_or_does_not_happen() {
    let sandbox = cloned();
    sandbox.git("app", &["switch", "-q", "-c", "side"]);
    sandbox.write("app/a.txt", "side\n");
    sandbox.git("app", &["commit", "-qam", "side"]);
    sandbox.git("app", &["switch", "-q", "main"]);
    // In the way of the other branch.
    sandbox.write("app/a.txt", "mine\n");
    let Failed { words } = switch_to(&branch(&sandbox, "side"), &copy(&sandbox, "app")) else { panic!("switched") };
    assert!(words.contains("a.txt"));
    assert_eq!((current(&sandbox).as_str(), text(&sandbox, "app/a.txt").as_str()), ("main", "mine\n"));
    // Not in the way: git carries it along.
    sandbox.git("app", &["restore", "a.txt"]);
    sandbox.write("app/b.txt", "mine\n");
    assert_eq!(switch_to(&branch(&sandbox, "side"), &copy(&sandbox, "app")), Done);
    assert_eq!((current(&sandbox).as_str(), text(&sandbox, "app/b.txt").as_str()), ("side", "mine\n"));
}

#[test]
fn will_not_switch_to_a_branch_another_worktree_has() {
    let sandbox = cloned();
    sandbox.git("app", &["worktree", "add", "-q", "-b", "parked", "../parked"]);
    let Failed { words } = switch_to(&branch(&sandbox, "parked"), &copy(&sandbox, "app")) else { panic!("switched") };
    assert!(words.contains("parked"));
    assert_eq!(current(&sandbox), "main");
}

#[test]
fn switching_to_a_branch_only_on_the_server_keeps_following_it() {
    let sandbox = cloned();
    sandbox.git("friend", &["switch", "-q", "-c", "share"]);
    sandbox.commit("friend", "share.txt");
    sandbox.git("friend", &["push", "-q", "origin", "share"]);
    sandbox.git("app", &["fetch", "-q"]);
    let share = branch(&sandbox, "share");
    assert_eq!(share.remote.as_deref(), Some("origin"));
    assert_eq!(switch_to(&share, &copy(&sandbox, "app")), Done);
    assert!(current(&sandbox) == "share" && sandbox.0.join("app/share.txt").exists());
    assert_eq!(says(&sandbox, "app", &["rev-parse", "--abbrev-ref", "share@{upstream}"]), "origin/share");
}

#[test]
fn creates_a_branch_from_where_it_is() {
    let sandbox = cloned();
    sandbox.write("app/b.txt", "mine\n");
    let seen = copy(&sandbox, "app");
    assert_eq!(create("fix/new", &seen), Done);
    assert_eq!((current(&sandbox), says(&sandbox, "app", &["rev-parse", "HEAD"])), ("fix/new".into(), seen.head));
    assert_eq!(text(&sandbox, "app/b.txt"), "mine\n");
    // A new branch has nothing to push to yet, so git must not point it at the one it came from.
    assert_eq!(says(&sandbox, "app", &["config", "--get", "branch.fix/new.merge"]), "");
    // Taken names and names git refuses leave the user where they are.
    let now = copy(&sandbox, "app");
    for name in ["fix/new", "main", "a..b", "-x", "", "with space", "bad~name"] {
        assert!(matches!(create(name, &now), Failed { .. }), "created {name}");
        assert_eq!(current(&sandbox), "fix/new");
    }
}

#[test]
fn creates_the_first_branch_of_a_new_project() {
    let sandbox = Sandbox::new();
    std::fs::create_dir_all(sandbox.0.join("app")).unwrap();
    sandbox.git("app", &["init", "-q", "-b", "main"]);
    assert_eq!(create("start", &copy(&sandbox, "app")), Done);
    assert_eq!(current(&sandbox), "start");
}

#[test]
fn never_writes_on_a_stale_copy() {
    let sandbox = cloned();
    let seen = copy(&sandbox, "app");
    sandbox.commit("app", "c.txt");
    assert_eq!(switch_to(&branch(&sandbox, "main"), &seen), ChangedMeanwhile);
    assert_eq!(create("new", &seen), ChangedMeanwhile);
    assert_eq!(push(&seen), ChangedMeanwhile);
}

/// The other side keeps a file this one ignores, such as the user's own .env.
#[test]
fn never_replaces_an_ignored_file() {
    let sandbox = cloned();
    sandbox.write("app/.git/info/exclude", ".env\n");
    let mine = |sandbox: &Sandbox| {
        assert_eq!((current(sandbox).as_str(), text(sandbox, "app/.env").as_str()), ("main", "MINE=1\n"));
    };
    // On another branch here.
    sandbox.git("app", &["switch", "-q", "-c", "side"]);
    sandbox.write("app/.env", "SIDE=1\n");
    sandbox.git("app", &["add", "-f", ".env"]);
    sandbox.git("app", &["commit", "-qm", "env"]);
    sandbox.git("app", &["switch", "-q", "main"]);
    sandbox.write("app/.env", "MINE=1\n");
    assert!(matches!(switch_to(&branch(&sandbox, "side"), &copy(&sandbox, "app")), Failed { .. }));
    mine(&sandbox);
    // On a branch that is only on the server.
    sandbox.git("friend", &["switch", "-q", "-c", "share"]);
    sandbox.write("friend/.env", "SERVER=1\n");
    sandbox.git("friend", &["add", "-f", ".env"]);
    sandbox.git("friend", &["commit", "-qm", "env"]);
    sandbox.git("friend", &["push", "-q", "origin", "share"]);
    sandbox.git("app", &["fetch", "-q"]);
    assert!(matches!(switch_to(&branch(&sandbox, "share"), &copy(&sandbox, "app")), Failed { .. }));
    mine(&sandbox);
    // In an update of this branch.
    sandbox.git("friend", &["push", "-q", "origin", "share:main"]);
    assert!(matches!(update(&copy(&sandbox, "app")), Failed { .. }));
    mine(&sandbox);
}

#[test]
fn will_not_lose_a_commit_made_on_no_branch() {
    let sandbox = cloned();
    sandbox.git("app", &["switch", "-q", "--detach"]);
    // Where main is too, so nothing can be lost.
    assert_eq!(switch_to(&branch(&sandbox, "main"), &copy(&sandbox, "app")), Done);
    sandbox.git("app", &["switch", "-q", "--detach"]);
    sandbox.commit("app", "here.txt");
    let seen = copy(&sandbox, "app");
    assert_eq!(switch_to(&branch(&sandbox, "main"), &seen), WouldLoseCommits);
    assert_eq!(says(&sandbox, "app", &["rev-parse", "HEAD"]), seen.head);
    // A new branch is the way to keep them.
    assert_eq!(create("keep", &seen), Done);
    assert_eq!(says(&sandbox, "app", &["rev-parse", "keep"]), seen.head);
}

#[test]
fn hides_secrets_and_knows_when_a_sign_in_is_missing() {
    assert_eq!(clean("fatal: https://me:secret@host.com/a and https://t@h.com"), "fatal: https://host.com/a and https://h.com");
    assert_eq!(clean("  mail me@host.com, see https://host.com/@me "), "mail me@host.com, see https://host.com/@me");
    let words = "fatal: could not read Username for 'https://github.com': terminal prompts disabled";
    assert_eq!(SignIn::needed(words, "https://github.com/a/b.git"),
               Some(SignIn { service: Service::GitHub, need: Need::Account, host: "github.com".into(), uses_ssh: false }));
    assert_eq!(SignIn::needed("Host key verification failed.", "git@gitlab.com:a/b.git").unwrap().need, Need::TrustServer);
    assert_eq!(SignIn::needed("lint failed", "https://github.com/a/b.git"), None);
}
