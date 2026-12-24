//! Uninstalls an app made up for the test: a line in this user's own list, and folders in a sandbox.
#![cfg(windows)]

mod common;
use common::Sandbox;
use prune_core::cleaner::{Note, Outcome, Reason};
use prune_core::disk_map::Places;
use prune_core::installed::{self, InstalledApp};
use prune_core::uninstaller::uninstall;
use std::process::Command;

const LIST: &str = r"HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall";

struct Listed { key: String, name: String, sandbox: Sandbox }

impl Listed {
    /// `command` gets the made-up line's own address.
    fn new(name: &str, command: impl Fn(&str) -> String) -> Listed {
        let name = format!("Prune Test {name} {}", std::process::id());
        let key = format!("{LIST}\\{}", name.replace(' ', ""));
        let sandbox = Sandbox::new();
        sandbox.write(&format!("Roaming/{name}/settings.json"), &"x".repeat(9_000));
        sandbox.write(&format!("Roaming/{name} Two/settings.json"), "x");
        for (value, text) in [("DisplayName", name.clone()), ("UninstallString", command(&key))] {
            assert!(Command::new("reg").args(["add", &key, "/v", value, "/d", &text, "/f"]).output().unwrap().status.success());
        }
        Listed { key, name, sandbox }
    }

    fn places(&self) -> Places {
        let at = |folder: &str| self.sandbox.path(folder);
        Places { home: at("home"), local: at("Local"), roaming: at("Roaming"), program_files: at("PF"), program_files_x86: at("PF86"), program_data: at("PD"), windows: std::env::var_os("SystemRoot").unwrap().into() }
    }

    fn app(&self) -> InstalledApp { installed::scan(&self.places(), &[]).into_iter().find(|app| app.name == self.name).unwrap() }
}

impl Drop for Listed {
    fn drop(&mut self) { let _ = Command::new("reg").args(["delete", &self.key, "/f"]).output(); }
}

fn system(program: &str) -> String { format!(r"{}\System32\{program}", std::env::var("SystemRoot").unwrap()) }

#[test]
fn runs_the_uninstaller_and_recycles_only_what_carries_the_name() {
    let listed = Listed::new("Goes", |key| format!("\"{}\" delete {key} /f", system("reg.exe")));
    let app = listed.app();
    assert_eq!(app.leftovers, [listed.sandbox.path("Roaming").join(&listed.name)]);
    assert_eq!(uninstall(&app, &app.leftovers, &listed.places()), Outcome::Done { freed: 0, note: Some(Note::LeftoversMoved { count: 1 }) });
    assert!(!app.leftovers[0].exists());
    assert!(listed.sandbox.path("Roaming").join(format!("{} Two", listed.name)).exists());
    assert_eq!(uninstall(&app, &app.leftovers, &listed.places()), Outcome::Skipped { reason: Reason::AlreadyGone });
}

#[test]
fn leaves_what_the_user_unticked() {
    let listed = Listed::new("Kept", |key| format!("\"{}\" delete {key} /f", system("reg.exe")));
    let app = listed.app();
    assert_eq!(uninstall(&app, &[], &listed.places()), Outcome::Done { freed: 0, note: None });
    assert!(app.leftovers[0].exists());
}

#[test]
fn keeps_everything_when_the_uninstaller_was_closed() {
    let listed = Listed::new("Stays", |_| format!("\"{}\" cmd", system("where.exe")));
    let app = listed.app();
    assert_eq!(uninstall(&app, &app.leftovers, &listed.places()), Outcome::Skipped { reason: Reason::NotRemoved });
    assert!(app.leftovers[0].exists());
}

#[test]
fn starts_nothing_when_the_uninstaller_changed() {
    let listed = Listed::new("Changed", |key| format!("\"{}\" delete {key} /f", system("reg.exe")));
    let app = listed.app();
    let other = format!("\"{}\" cmd", system("where.exe"));
    assert!(Command::new("reg").args(["add", &listed.key, "/v", "UninstallString", "/d", &other, "/f"]).output().unwrap().status.success());
    assert_eq!(uninstall(&app, &app.leftovers, &listed.places()), Outcome::Skipped { reason: Reason::ChangedSinceScan });
    assert!(app.leftovers[0].exists());
}

#[test]
fn reads_the_list_of_this_pc() {
    let apps = installed::scan(&Places::of_this_user().unwrap(), &[]);
    assert!(apps.iter().all(|app| !app.name.is_empty() && app.app_bytes >= 0));
    println!("{} apps, {} with a known folder", apps.len(), apps.iter().filter(|app| app.folder.is_some()).count());
}
