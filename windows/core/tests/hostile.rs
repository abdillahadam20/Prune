//! Projects whose settings name a program wherever git takes one. The program notes that it ran.

mod common;

use common::Sandbox;
use prune_core::cleaner::{remove_worktree, Outcome};
use prune_core::branches::Branch;
use prune_core::git_writer::{self, GitOutcome};
use prune_core::{history, shell, work, work_details, working_copy};

/// Git for Windows brings the shell that runs these.
fn trap(box_: &Sandbox, name: &str) -> String { format!("sh '{}' {name}", box_.path("trap.sh").to_string_lossy().replace('\\', "/")) }

fn hostile(box_: &Sandbox, folder: &str) {
    std::fs::create_dir_all(box_.path(folder)).unwrap();
    box_.git(folder, &["init", "-q", "-b", "main"]);
    for name in ["a.txt", "b.bin"] { box_.write(&format!("{folder}/{name}"), "one\n") }
    box_.git(folder, &["add", "."]);
    box_.git(folder, &["commit", "-qm", "one"]);
    box_.write(&format!("{folder}/.gitattributes"), "*.txt filter=own diff=own\n*.bin filter=lfs\n");
    box_.write("trap.sh", &format!("echo \"$1\" >> '{}'\ncat\n", box_.path("ran").to_string_lossy().replace('\\', "/")));
    for (key, name) in [("core.fsmonitor", "monitor"), ("filter.own.clean", "clean"), ("filter.own.smudge", "smudge"), ("filter.lfs.clean", "lfs"),
                        ("lfs.extension.own.clean", "extension"), ("diff.external", "external"), ("diff.own.textconv", "textconv"),
                        ("diff.own.command", "command"), ("gpg.program", "gpg")] { box_.git(folder, &["config", key, &trap(box_, name)]) }
    for (key, value) in [("filter.own.required", "true"), ("log.showSignature", "true"), ("protocol.ext.allow", "always")] { box_.git(folder, &["config", key, value]) }
    // Any other content, and another length so that a wrong answer about the date cannot hide it.
    for name in ["a.txt", "b.bin"] { box_.write(&format!("{folder}/{name}"), "one and two\n") }
}

#[test]
fn reading_a_project_never_starts_what_it_names() {
    let box_ = Sandbox::new();
    hostile(&box_, "app");
    hostile(&box_, "app/part");
    // A project inside a project has settings of its own.
    box_.write("app/.gitmodules", "[submodule \"part\"]\n\tpath = part\n\turl = ../part\n");
    let head = shell::git(&["rev-parse", "HEAD"], &box_.path("app/part")).unwrap();
    box_.git("app", &["-c", "core.fsmonitor=false", "update-index", "--add", "--cacheinfo", &format!("160000,{},part", head.trim())]);
    // Plain git walks into it, or this test would prove nothing.
    box_.git_may_fail("app", &["status", "--porcelain"]);
    assert!(box_.path("ran").exists());
    std::fs::remove_file(box_.path("ran")).unwrap();

    let app = box_.path("app");
    let copy = working_copy::read(&app).unwrap();
    for name in ["a.txt", "part"] { assert!(copy.files.iter().any(|file| file.path == name), "{name}") }
    for file in &copy.files { working_copy::diff(file, &app); }
    let changed = copy.files.iter().find(|file| file.path == "a.txt").unwrap();
    assert!(working_copy::diff(changed, &app).unwrap().iter().any(|line| line.text.contains("one and two")));
    let items = work::inspect_repo(&app, &[]);
    assert_eq!(items[0].uncommitted_files, Some(5));
    for item in &items { work_details::details(item); }
    work::has_only_main_files(&box_.path("app/part"), Some(&"main".into()));
    shell::git(&["hash-object", "--", "a.txt", "b.bin"], &app).unwrap();
    assert!(work::holder(&items[0].worktree.head, &app, &[]).is_some());
    shell::git(&["log", "--shortstat", "-3"], &app).unwrap();
    assert!(!box_.path("ran").exists(), "ran: {}", std::fs::read_to_string(box_.path("ran")).unwrap_or_default());
}

#[test]
fn a_project_with_missing_files_is_not_fetched() {
    let box_ = Sandbox::new();
    hostile(&box_, "app");
    let blob = shell::git(&["rev-parse", "HEAD:a.txt"], &box_.path("app")).unwrap();
    let object = box_.path("app/.git/objects").join(&blob[..2]).join(blob[2..].trim());
    // Git marks its files read-only, and Windows does not delete those.
    std::fs::rename(object, box_.path("missing")).unwrap();
    for (key, value) in [("core.repositoryFormatVersion", "1"), ("extensions.partialClone", "origin"), ("remote.origin.promisor", "true"),
                         ("remote.origin.url", &format!("ext::{}", trap(&box_, "fetch")))] { box_.git("app", &["config", key, value]) }
    let _ = std::fs::remove_file(box_.path("ran"));
    shell::git(&["diff", "--no-ext-diff", "--no-textconv", "HEAD"], &box_.path("app"));
    assert!(!box_.path("ran").exists());
}

/// A project that is already committed.
fn plain(box_: &Sandbox, folder: &str) {
    std::fs::create_dir_all(box_.path(folder)).unwrap();
    box_.git(folder, &["init", "-q", "-b", "main"]);
    box_.commit(folder, "a.txt");
    box_.write("trap.sh", &format!("echo \"$1\" >> '{}'\ncat\n", box_.path("ran").to_string_lossy().replace('\\', "/")));
}
fn slashed(path: std::path::PathBuf) -> String { path.to_string_lossy().replace('\\', "/") }

/// `--output=file` would make git write over that file.
#[test]
fn names_in_a_project_are_never_read_as_options() {
    let box_ = Sandbox::new();
    plain(&box_, "app");
    box_.git("app", &["worktree", "add", "-q", "-b", "fix", "../fix"]);
    box_.write("precious.txt", "precious");
    let fix = slashed(box_.path("fix"));
    box_.write("app/.git/worktrees/fix/gitdir", &format!("{fix}\nHEAD --output=../precious.txt\nbranch refs/heads/x\n\nworktree {fix}/.git\n"));
    let is_whole = || std::fs::read_to_string(box_.path("precious.txt")).unwrap() == "precious";
    work::inspect_repo(&box_.path("app"), &[]);
    assert!(is_whole());
    box_.write("app/.git/refs/remotes/origin/HEAD", &format!("ref: refs/heads/--output={}\n", slashed(box_.path("precious.txt"))));
    assert!(work::base_refs(&box_.path("app")).iter().all(|name| !name.starts_with('-')));
    history::lines(&box_.path("app"));
    work::inspect_repo(&box_.path("app"), &[]);
    assert!(is_whole());
    let copy = working_copy::read(&box_.path("app")).unwrap();
    let branch = Branch { name: "-Cmain".into(), remote: None, folder: None, date: 0 };
    assert!(matches!(git_writer::switch_to(&branch, &copy), GitOutcome::Failed { .. }));
}

#[test]
fn removing_a_task_never_starts_what_only_that_task_names() {
    let box_ = Sandbox::new();
    plain(&box_, "app");
    box_.write("app/.gitattributes", "*.txt filter=own\n");
    box_.git("app", &["add", "."]);
    box_.git("app", &["commit", "-qm", "two"]);
    box_.git("app", &["worktree", "add", "-q", "-b", "fix", "../fix"]);
    box_.commit("fix", "b.md");
    box_.git("app", &["merge", "-q", "--no-ff", "-m", "merge", "fix"]);
    box_.write("own.config", &format!("[filter \"own\"]\n\tclean = {}\n", trap(&box_, "clean")));
    box_.git("app", &["config", "includeIf.gitdir:**/worktrees/**.path", &slashed(box_.path("own.config"))]);
    // The same words with another date, so git has to compare.
    box_.write("fix/a.txt", "a.txt");
    let item = work::inspect_repo(&box_.path("app"), &[]).into_iter().find(|item| !item.worktree.is_main).unwrap();
    box_.write("fix/a.txt", "a.txt");
    assert!(matches!(remove_worktree(&item), Outcome::Done { .. }));
    assert!(!box_.path("ran").exists());
}

#[test]
fn looking_at_a_project_inside_a_project_never_starts_what_it_names() {
    let box_ = Sandbox::new();
    plain(&box_, "app");
    plain(&box_, "app/part");
    let old = shell::git(&["rev-parse", "HEAD"], &box_.path("app/part")).unwrap();
    box_.write("app/.gitmodules", "[submodule \"part\"]\n\tpath = part\n\turl = ../part\n");
    box_.git("app", &["update-index", "--add", "--cacheinfo", &format!("160000,{},part", old.trim())]);
    box_.git("app", &["add", ".gitmodules"]);
    box_.git("app", &["commit", "-qm", "two"]);
    box_.commit("app/part", "b.txt");
    box_.git("app", &["config", "diff.submodule", "diff"]);
    box_.git("app/part", &["config", "diff.external", &trap(&box_, "external")]);
    let app = box_.path("app");
    let files = working_copy::read(&app).unwrap().files;
    assert!(files.iter().any(|file| file.path == "part"));
    for file in &files { working_copy::diff(file, &app); }
    assert!(!box_.path("ran").exists());
}

/// Its list of tasks is a file that can name any folder on the PC.
#[test]
fn a_project_cannot_list_a_folder_of_someone_else() {
    let box_ = Sandbox::new();
    for folder in ["app", "other"] { plain(&box_, folder) }
    box_.git("app", &["worktree", "add", "-q", "-b", "fix", "../fix"]);
    let count = || work::inspect_repo(&box_.path("app"), &[]).len();
    assert_eq!(count(), 2);
    box_.write("app/.git/worktrees/fix/gitdir", &format!("{}\n", slashed(box_.path("other/.git"))));
    assert_eq!(count(), 1);
}
