mod common;

use common::Sandbox;
use prune_core::cleaner::{remove_entry, Outcome, Reason, Way};
use prune_core::folder_contents::{are_twins, scan, Blocker, FolderEntry, Group, Guard, Kind};
use std::collections::HashMap;

const DAY: i64 = 86_400;

fn now() -> i64 { prune_core::work::now() }
fn guard(box_: &Sandbox) -> Guard {
    Guard { home: box_.path("Users/dina"), own_places: vec![box_.path("Users/dina/Documents")], off_limits: vec![box_.path("Windows"), box_.path("Users/dina/AppData")] }
}
fn found(box_: &Sandbox, folder: &str, later: i64) -> HashMap<String, FolderEntry> {
    scan(&box_.path(folder), &guard(box_), now() + later * DAY).entries.into_iter().map(|entry| (entry.path.file_name().unwrap().to_string_lossy().into_owned(), entry)).collect()
}
fn page(text: &str) -> String { text.repeat(5000) }

#[test]
fn puts_every_entry_in_one_group() {
    let box_ = Sandbox::new();
    let at = |name: &str| format!("Users/dina/Downloads/{name}");
    for name in ["setup.exe", "setup copy.exe"] { box_.write(&at(name), &page("s")) }
    for name in ["letter.pdf", "letter (1).pdf", "letter (2).pdf"] { box_.write(&at(name), &page("l")) }
    box_.write(&at("same size.pdf"), &page("r"));
    box_.write(&at("Photos/one.jpg"), &page("p"));
    box_.write(&at("Photos/.hidden"), &page("h"));
    box_.write(&at("photos.tar.gz"), &page("zz"));
    box_.write(&at("other.zip"), &page("yyy"));
    box_.write(&at("Screenshot 2026.png"), &page("shot"));
    for name in [".secret", "~$letter.docx", "desktop.ini"] { box_.write(&at(name), "x") }

    let fresh = found(&box_, "Users/dina/Downloads", 0);
    assert_eq!(fresh.len(), 10);
    let group = |name: &str| fresh[name].group;
    assert_eq!([group("setup.exe"), group("setup copy.exe")], [Group::Installer; 2]);
    assert_eq!([group("letter.pdf"), group("same size.pdf"), group("other.zip"), group("Screenshot 2026.png")], [Group::Rest; 4]);
    assert_eq!([group("letter (1).pdf"), group("letter (2).pdf")], [Group::Twin; 2]);
    assert!(fresh["letter (1).pdf"].twin.as_ref().unwrap().ends_with("letter.pdf"));
    assert_eq!(group("photos.tar.gz"), Group::Unpacked);
    assert_eq!((fresh["Photos"].kind, fresh["Photos"].file_count), (Kind::Folder, Some(2)));
    assert!(fresh.values().all(|entry| entry.blocker.is_none() && entry.bytes > 0));

    assert_eq!(found(&box_, "Users/dina/Downloads", 40)["Screenshot 2026.png"].group, Group::Screenshot);
    let old = found(&box_, "Users/dina/Downloads", 200);
    assert_eq!([old["letter.pdf"].group, old["Photos"].group], [Group::Untouched; 2]);
    assert_eq!([old["setup.exe"].group, old["letter (1).pdf"].group], [Group::Installer, Group::Twin]);
}

#[test]
fn never_offers_projects_or_what_windows_needs() {
    let box_ = Sandbox::new();
    for path in ["Users/dina/Documents/Code/app/.git/HEAD", "Users/dina/Documents/Code/app/src/a.rs", "Users/dina/Documents/notes.txt",
                 "Users/dina/AppData/Local/thing.zip", "Users/dina/setup.exe", "Users/other/a.txt", "Windows/System32/a.dll", "Games/a.txt"] { box_.write(path, &page("x")) }
    let blocker = |folder: &str, name: &str| found(&box_, folder, 0)[name].blocker;
    assert_eq!(blocker("Users/dina/Documents", "Code"), Some(Blocker::Project));
    assert_eq!(blocker("Users/dina/Documents/Code/app/src", "a.rs"), Some(Blocker::Project));
    assert_eq!(blocker("Users/dina/Documents", "notes.txt"), None);
    for name in ["Documents", "AppData"] { assert_eq!(blocker("Users/dina", name), Some(Blocker::System)) }
    assert_eq!(blocker("Users/dina", "setup.exe"), None);
    assert_eq!(blocker("Users/dina/AppData/Local", "thing.zip"), Some(Blocker::System));
    for name in ["dina", "other"] { assert_eq!(blocker("Users", name), Some(Blocker::System)) }
    for name in ["Users", "Windows"] { assert_eq!(blocker(".", name), Some(Blocker::System)) }
    assert_eq!(blocker(".", "Games"), None);
    assert!(!scan(&box_.path("missing"), &guard(&box_), now()).is_readable);

    for (folder, name) in [("Users/dina/Documents", "Code"), ("Users/dina", "AppData"), (".", "Windows")] {
        let entry = &found(&box_, folder, 0)[name];
        assert_eq!(remove_entry(entry, Way::Permanent, &guard(&box_)), Outcome::Skipped { reason: Reason::OffLimits });
        assert!(entry.path.exists());
    }
}

#[test]
fn removes_only_what_is_still_the_same() {
    let box_ = Sandbox::new();
    let at = |name: &str| format!("Users/dina/Downloads/{name}");
    for name in ["a.pdf", "a (1).pdf", "a (2).pdf"] { box_.write(&at(name), &page("a")) }
    for name in ["Trip/one.jpg", "Work/one.txt"] { box_.write(&at(name), &page("t")) }
    box_.write(&at("edited.txt"), &page("e"));
    let seen = found(&box_, "Users/dina/Downloads", 0);
    let remove = |name: &str| remove_entry(&seen[name], Way::Permanent, &guard(&box_));
    let skipped = |reason| Outcome::Skipped { reason };

    assert!(are_twins(&seen["a.pdf"].path, &seen["a (1).pdf"].path) && !are_twins(&seen["a.pdf"].path, &seen["a.pdf"].path));
    assert!(matches!(remove("a (1).pdf"), Outcome::Done { freed: 1.., note: None }));
    assert_eq!(remove("a (1).pdf"), skipped(Reason::AlreadyGone));
    // The one that was going to stay is gone, so its copy is the last one.
    std::fs::remove_file(&seen["a.pdf"].path).unwrap();
    assert_eq!(remove("a (2).pdf"), skipped(Reason::TwinGone));
    box_.write(&at("edited.txt"), &page("ee"));
    assert_eq!(remove("edited.txt"), skipped(Reason::ChangedSinceScan));
    box_.write(&at("Trip/two.jpg"), &page("t"));
    assert_eq!(remove("Trip"), skipped(Reason::ChangedSinceScan));
    // It became a project after the scan.
    box_.write(&at("Work/.git/HEAD"), "x");
    assert_eq!(remove("Work"), skipped(Reason::OffLimits));
    assert!(["a (2).pdf", "Trip", "Work", "edited.txt"].iter().all(|name| seen[*name].path.exists()));
    let trip = &found(&box_, "Users/dina/Downloads", 0)["Trip"];
    assert!(matches!(remove_entry(trip, Way::Permanent, &guard(&box_)), Outcome::Done { .. }));
    assert!(!trip.path.exists());
}
