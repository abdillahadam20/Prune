//! Programs that open together with Windows or a Linux desktop. Only reads: turning one off happens in its own settings.

use crate::apps::{described, FileText};
use crate::icons::IconSource;
use crate::installed::split_command;
use crate::registry::{Hive, Key};
use serde::Serialize;
use std::collections::HashMap;
use std::path::{Path, PathBuf};

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct StartupItem {
    pub id: String,
    pub name: String,
    /// The maker as the program itself says. Anyone can write that, so it proves nothing.
    pub maker: Option<String>,
    /// What Windows starts, word for word.
    pub command: String,
    /// The program or shortcut on disk. None when the command names none that can be told for sure.
    pub file: Option<PathBuf>,
    /// The file it names is gone, so nothing starts.
    pub is_missing: bool,
    /// For every user of this PC, not only this one.
    pub is_for_everyone: bool,
    pub is_on: bool,
    #[serde(skip)]
    pub icon: Option<IconSource>,
}

const RUN: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
const APPROVED: &str = r"Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved";

/// By name. Services start in another way and are not in here.
#[cfg(target_os = "linux")]
pub fn items(_: &Folders) -> Vec<StartupItem> {
    let mut found: Vec<StartupItem> = crate::desktop::autostart().into_iter().map(|(launcher, is_for_everyone)| {
        let first = crate::desktop::words(&launcher.command).into_iter().find(|word| word != "env" && !word.contains('='));
        StartupItem {
            id: format!("{}:{}", if is_for_everyone { "all" } else { "own" }, launcher.id), maker: None, is_for_everyone, is_on: !launcher.is_off,
            is_missing: first.is_none_or(|program| crate::desktop::in_path(&program).is_none()), icon: launcher.picture(),
            name: launcher.name, command: launcher.command, file: Some(launcher.file),
        }
    }).collect();
    found.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()).then_with(|| a.id.cmp(&b.id)));
    found
}

/// By name. Tasks, services and Store apps start in other ways and are not in here.
#[cfg(not(target_os = "linux"))]
pub fn items(folders: &Folders) -> Vec<StartupItem> {
    let mut found = vec![];
    // Windows keeps the switches of 32-bit programs beside those of the others.
    for (hive, switches_in, switches, prefix) in [(Hive::User, Hive::User, "Run", "user"), (Hive::Pc64, Hive::Pc64, "Run", "pc64"), (Hive::Pc32, Hive::Pc64, "Run32", "pc32")] {
        let Some(key) = Key::open(hive, RUN) else { continue };
        let switches = switched(switches_in, switches);
        for value in key.names() {
            let Some(command) = key.text(&value) else { continue };
            found.push(of_command(format!("{prefix}:{value}"), &value, command, hive != Hive::User, is_on(&switches, &value)));
        }
    }
    for (folder, hive, prefix) in [(&folders.user, Hive::User, "own"), (&folders.everyone, Hive::Pc64, "all")] {
        let switches = switched(hive, "StartupFolder");
        found.extend(in_folder(folder, prefix, hive != Hive::User, &switches));
    }
    found.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()).then_with(|| a.id.cmp(&b.id)));
    found
}

/// The two Startup folders of the Start menu.
pub struct Folders { pub user: PathBuf, pub everyone: PathBuf }

impl Folders {
    pub fn of_this_user() -> Option<Folders> {
        // The folders of a Linux desktop are known to `desktop`.
        if cfg!(target_os = "linux") { return Some(Folders { user: PathBuf::new(), everyone: PathBuf::new() }) }
        let menu = |name: &str| Some(["Microsoft", "Windows", "Start Menu", "Programs", "Startup"].iter().fold(PathBuf::from(std::env::var_os(name)?), |path, part| path.join(part)));
        Some(Folders { user: menu("APPDATA")?, everyone: menu("ProgramData")? })
    }
}

fn of_command(id: String, value: &str, command: String, is_for_everyone: bool, is_on: bool) -> StartupItem {
    // First as if it is there, to tell a missing file from a command that cannot be read.
    let named = split_command(&command, |_| true).map(|(program, _)| program);
    let file = split_command(&command, Path::is_file).map(|(program, _)| program);
    let text = |which| file.as_deref().and_then(|file| described(file, which));
    StartupItem {
        id, name: text(FileText::Description).unwrap_or_else(|| value.to_string()), maker: text(FileText::Company), command,
        is_missing: file.is_none() && named.is_some(), icon: file.as_deref().and_then(IconSource::of_program), file, is_for_everyone, is_on,
    }
}

fn in_folder(folder: &Path, prefix: &str, is_for_everyone: bool, switches: &HashMap<String, bool>) -> Vec<StartupItem> {
    let files = std::fs::read_dir(folder).map(|entries| entries.flatten().map(|entry| entry.path()).collect::<Vec<_>>()).unwrap_or_default();
    files.into_iter().filter(|path| path.is_file()).filter_map(|path| {
        let file = path.file_name()?.to_string_lossy().into_owned();
        if file.eq_ignore_ascii_case("desktop.ini") { return None }
        Some(StartupItem {
            id: format!("{prefix}:{file}"), name: path.file_stem()?.to_string_lossy().into_owned(), maker: None, command: path.to_string_lossy().into_owned(),
            is_missing: false, icon: IconSource::of_program(&path), is_for_everyone, is_on: is_on(switches, &file), file: Some(path),
        })
    }).collect()
}

/// What the user switched on or off in Settings or the Task Manager, by name.
fn switched(hive: Hive, list: &str) -> HashMap<String, bool> {
    Key::open(hive, &format!("{APPROVED}\\{list}")).map(|key| key.values()).unwrap_or_default().into_iter()
        // The first number is odd for "off".
        .filter_map(|(name, bytes)| Some((name.to_lowercase(), bytes.first()? % 2 == 0))).collect()
}

/// Something that was never switched has no entry, and starts.
fn is_on(switches: &HashMap<String, bool>, name: &str) -> bool { switches.get(&name.to_lowercase()).copied().unwrap_or(true) }

/// Windows' own page about a file, with its version, maker and signature.
#[cfg(windows)]
pub fn show_properties(file: &Path) -> bool {
    use windows::core::{w, HSTRING, PCWSTR};
    use windows::Win32::UI::Shell::{ShellExecuteExW, SEE_MASK_INVOKEIDLIST, SHELLEXECUTEINFOW};
    use windows::Win32::UI::WindowsAndMessaging::SW_SHOWNORMAL;
    let file = HSTRING::from(file);
    let mut info = SHELLEXECUTEINFOW {
        cbSize: size_of::<SHELLEXECUTEINFOW>() as u32, fMask: SEE_MASK_INVOKEIDLIST, lpVerb: w!("properties"), lpFile: PCWSTR(file.as_ptr()), nShow: SW_SHOWNORMAL.0, ..Default::default()
    };
    // SAFETY: the texts outlive the call, and `cbSize` is the size of what is handed over.
    unsafe { ShellExecuteExW(&mut info) }.is_ok()
}
#[cfg(not(windows))]
pub fn show_properties(_: &Path) -> bool { false }

/// A search for what a program is, with only its name and maker in it.
pub fn search_page(item: &StartupItem) -> String {
    let words = [Some(item.name.as_str()), item.maker.as_deref()].into_iter().flatten().collect::<Vec<_>>().join(" ");
    let written: String = words.bytes().map(|byte| if byte.is_ascii_alphanumeric() { char::from(byte).to_string() } else { format!("%{byte:02X}") }).collect();
    format!("https://www.google.com/search?q={written}")
}

/// The system's own page where programs that start by themselves are switched off. None when this desktop has none Prune knows.
pub fn settings() -> Option<std::process::Command> {
    own_page("ms-settings:startupapps", &[("gnome-session-properties", ""), ("cinnamon-settings", "startup"), ("mate-session-properties", ""), ("xfce4-session-settings", ""), ("systemsettings", "kcm_autostart"), ("gnome-tweaks", "")])
}

/// The system's own list of apps, where they are removed.
pub fn app_list() -> Option<std::process::Command> {
    own_page("ms-settings:appsfeatures", &[("mintinstall", ""), ("snap-store", ""), ("gnome-software", ""), ("plasma-discover", "")])
}

#[cfg(windows)]
fn own_page(page: &str, _: &[(&str, &str)]) -> Option<std::process::Command> {
    let mut explorer = crate::shell::command("explorer");
    explorer.arg(page);
    Some(explorer)
}
#[cfg(target_os = "linux")]
fn own_page(_: &str, programs: &[(&str, &str)]) -> Option<std::process::Command> {
    let (program, word) = programs.iter().find_map(|(program, word)| Some((crate::desktop::in_path(program)?, word)))?;
    let mut command = crate::shell::command(&program.to_string_lossy());
    if !word.is_empty() { command.arg(word); }
    Some(command)
}
#[cfg(not(any(windows, target_os = "linux")))]
fn own_page(_: &str, _: &[(&str, &str)]) -> Option<std::process::Command> { None }

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn tells_what_starts_and_what_is_gone() {
        let folder = std::env::temp_dir().join(format!("prune startup {}", std::process::id()));
        std::fs::create_dir_all(&folder).unwrap();
        let program = folder.join("My App.exe");
        std::fs::write(&program, "x").unwrap();
        std::fs::write(folder.join("Notes.lnk"), "x").unwrap();
        std::fs::write(folder.join("desktop.ini"), "x").unwrap();

        let of = |command: String| of_command("user:x".into(), "x", command, false, true);
        let there = of(format!("\"{}\" --hidden", program.display()));
        assert!(there.file.as_deref() == Some(&program) && !there.is_missing && there.name == "x", "{there:?}");
        assert_eq!(of(format!("{} /tray", program.display())).file, Some(program.clone()));
        let gone = of(format!("\"{}\"", folder.join("gone.exe").display()));
        assert!(gone.file.is_none() && gone.is_missing);
        // Not a path, so it cannot be told what runs.
        let unclear = of("rundll32 something".into());
        assert!(unclear.file.is_none() && !unclear.is_missing);
        assert_eq!(search_page(&StartupItem { name: "Café & Co".into(), maker: Some("A".into()), ..unclear }), "https://www.google.com/search?q=Caf%C3%A9%20%26%20Co%20A");

        let switches = HashMap::from([("notes.lnk".to_string(), false)]);
        let mut found = in_folder(&folder, "own", false, &switches);
        found.sort_by(|a, b| a.name.cmp(&b.name));
        assert_eq!(found.iter().map(|item| (item.name.as_str(), item.is_on)).collect::<Vec<_>>(), [("My App", true), ("Notes", false)]);
        std::fs::remove_dir_all(folder).unwrap();
    }

    #[cfg(windows)]
    #[test]
    fn reads_the_list_of_this_computer() {
        let items = items(&Folders::of_this_user().unwrap());
        assert!(items.iter().all(|item| !item.name.is_empty() && !item.command.is_empty()), "{items:?}");
    }
}
