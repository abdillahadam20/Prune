//! Apps that came with an uninstaller, from the same list as Windows' own Settings. Only reads.

use crate::disk_map::Places;
use crate::folder_size::FolderSize;
use crate::icons::IconSource;
use crate::parallel;
use crate::paths::{is_inside, is_link, key};
use crate::processes::RunningProcess;
use crate::registry::{Hive, Key};
use serde::Serialize;
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;

const LIST: &str = r"Software\Microsoft\Windows\CurrentVersion\Uninstall";
const RARE_AFTER: i64 = 90 * 86_400;

/// What the last-use date is based on.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Evidence { Opened, DataChanged, Installed }

/// Why Prune will not uninstall it.
#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Blocker {
    /// Its uninstaller is not a program Prune can name and start.
    NoUninstaller,
    /// Linux removes apps with a password and may take others along, so that stays with its own app store.
    AppStore,
}

/// The program and what it is given, never read by a shell.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct Uninstall { pub program: PathBuf, pub arguments: String }

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct InstalledApp {
    /// Where it stands in the list of Windows.
    pub id: String,
    pub name: String,
    pub publisher: Option<String>,
    /// Its own folder. None when it is unknown or not its own.
    pub folder: Option<PathBuf>,
    #[serde(skip)]
    pub uninstall: Option<Uninstall>,
    #[serde(skip)]
    pub icon: Option<IconSource>,
    /// A program from its folder is open. Prune closes it before the uninstaller starts.
    pub is_running: bool,
    pub last_sign: Option<i64>,
    pub evidence: Option<Evidence>,
    /// The day it was installed or last updated, or else when its folder was made.
    pub installed_at: Option<i64>,
    /// Folders for data that carry exactly its name.
    pub leftovers: Vec<PathBuf>,
    /// What each of them takes, in the same order. Empty until measured.
    pub leftover_sizes: Vec<i64>,
    /// Measured, or else what its installer wrote down. Zero when neither is known.
    pub app_bytes: i64,
    pub leftover_bytes: i64,
    pub blocker: Option<Blocker>,
}

impl InstalledApp {
    /// No sign of use for three months. Without its folder an opening cannot be recognised, so then nothing is claimed.
    pub fn is_rare(&self, now: i64) -> bool {
        !self.is_running && self.folder.is_some() && self.last_sign.is_some_and(|last| now - last > RARE_AFTER)
    }
}

/// One line of the list, as the installer wrote it.
#[derive(Clone, Debug, Default)]
pub(crate) struct Entry {
    pub id: String, pub key: String, pub name: String, pub publisher: Option<String>, pub location: Option<String>,
    pub command: Option<String>, pub estimated_kb: u32, pub install_date: Option<String>, pub is_msi: bool, pub icon: Option<String>,
}

/// Biggest first, with sizes.
pub fn scan(places: &Places, processes: &[RunningProcess]) -> Vec<InstalledApp> {
    let mut apps = find(places, processes);
    let size = |folder: &PathBuf| FolderSize::measure(folder).freeable();
    let sizes = parallel::each(&apps, parallel::SIZES, |app| (app.folder.as_ref().map(size), app.leftovers.iter().map(size).collect()));
    for (app, (own, leftovers)) in apps.iter_mut().zip(sizes) {
        if let Some(bytes) = own { app.app_bytes = bytes }
        app.leftover_sizes = leftovers;
        app.leftover_bytes = app.leftover_sizes.iter().sum();
    }
    apps.sort_by(|a, b| (b.app_bytes + b.leftover_bytes).cmp(&(a.app_bytes + a.leftover_bytes)).then_with(|| a.name.cmp(&b.name)));
    apps
}

/// The apps in the menu. Prune only lists them on Linux.
#[cfg(target_os = "linux")]
pub fn find(_: &Places, processes: &[RunningProcess]) -> Vec<InstalledApp> {
    let packages = crate::packages::sizes();
    crate::desktop::launchers().into_iter().filter(|launcher| !launcher.is_hidden && launcher.id != "prune" && launcher.id != "Prune").map(|launcher| InstalledApp {
        app_bytes: packages.of(&launcher), is_running: crate::desktop::is_running(&launcher, processes), icon: launcher.picture(),
        id: launcher.id, name: launcher.name, publisher: None, folder: None, uninstall: None, last_sign: None, evidence: None, installed_at: None,
        leftovers: vec![], leftover_sizes: vec![], leftover_bytes: 0, blocker: Some(Blocker::AppStore),
    }).collect()
}

/// Everything except the measured sizes, so an app can be checked again quickly before it is removed.
#[cfg(not(target_os = "linux"))]
pub fn find(places: &Places, processes: &[RunningProcess]) -> Vec<InstalledApp> {
    describe(&entries(), places, processes, &openings(places))
}

pub(crate) fn is_listed(id: &str) -> bool { entries().iter().any(|entry| entry.id == id) }

fn describe(entries: &[Entry], places: &Places, processes: &[RunningProcess], openings: &HashMap<String, i64>) -> Vec<InstalledApp> {
    let uninstalls: Vec<Option<Uninstall>> = entries.iter().map(|entry| uninstall(entry, places)).collect();
    let folders: Vec<Option<PathBuf>> = entries.iter().zip(&uninstalls).map(|(entry, uninstall)| {
        // Many installers leave the place out, but keep the uninstaller in it.
        let named = entry.location.as_ref().map(|text| PathBuf::from(text.trim_matches('"')));
        let beside = || uninstall.as_ref().filter(|_| !entry.is_msi).and_then(|uninstall| uninstall.program.parent()).map(Path::to_path_buf);
        named.filter(|folder| is_own_folder(folder, places)).or_else(|| beside().filter(|folder| is_own_folder(folder, places)))
    }).collect();
    entries.iter().enumerate().map(|(index, entry)| {
        let others = || entries.iter().enumerate().filter(|(other, _)| *other != index);
        // A folder that also holds another app says nothing about this one.
        let folder = folders[index].clone().filter(|folder| !others().any(|(other, _)| folders[other].as_ref().is_some_and(|theirs| is_inside(theirs, folder))));
        let is_name_shared = others().any(|(_, other)| other.name.eq_ignore_ascii_case(&entry.name));
        let leftovers = if is_name_shared { vec![] } else { leftovers(&entry.name, entry.publisher.as_deref(), folder.as_deref(), places) };
        let opened = folder.as_ref().and_then(|folder| openings.iter().filter(|(program, _)| is_inside(Path::new(program), folder)).map(|(_, at)| *at).max());
        let changed = leftovers.iter().flat_map(|folder| children(folder).into_iter().chain([folder.clone()])).filter_map(|path| changed_at(&path)).max();
        let installed = entry.install_date.as_deref().and_then(day);
        let now = crate::work::now();
        let sign = [(opened, Evidence::Opened), (changed, Evidence::DataChanged), (installed, Evidence::Installed)].into_iter()
            .filter_map(|(at, evidence)| Some((at.filter(|at| *at <= now)?, evidence))).max_by_key(|(at, _)| *at);
        let is_running = folder.as_ref().is_some_and(|folder| processes.iter().any(|process| process.program.as_ref().is_some_and(|program| is_inside(program, folder))));
        InstalledApp {
            id: entry.id.clone(), name: entry.name.clone(), publisher: entry.publisher.clone(), installed_at: installed.or_else(|| folder.as_deref().and_then(made_at)), folder, leftovers, leftover_sizes: vec![],
            last_sign: sign.map(|(at, _)| at), evidence: sign.map(|(_, evidence)| evidence),
            app_bytes: i64::from(entry.estimated_kb) * 1024, leftover_bytes: 0,
            is_running,
            blocker: uninstalls[index].is_none().then_some(Blocker::NoUninstaller),
            uninstall: uninstalls[index].clone(), icon: entry.icon.as_deref().and_then(IconSource::parse),
        }
    }).collect()
}

fn entries() -> Vec<Entry> {
    let mut found = vec![];
    for (hive, prefix) in [(Hive::User, "user"), (Hive::Pc64, "pc64"), (Hive::Pc32, "pc32")] {
        let Some(list) = Key::open(hive, LIST) else { continue };
        for name in list.children() {
            let Some(item) = Key::open(hive, &format!("{LIST}\\{name}")) else { continue };
            // Parts of Windows, updates of other apps, and what its maker does not want removed are not shown by Windows either.
            let is_hidden = item.number("SystemComponent") == Some(1) || item.number("NoRemove") == Some(1) || item.text("ParentKeyName").is_some() || item.text("ReleaseType").is_some();
            let Some(title) = item.text("DisplayName").filter(|title| !is_hidden && !is_needed_by_others(title, item.text("Publisher").as_deref())) else { continue };
            found.push(Entry {
                id: format!("{prefix}:{name}"), key: name, name: title, publisher: item.text("Publisher"), location: item.text("InstallLocation"),
                command: item.text("UninstallString"), estimated_kb: item.number("EstimatedSize").unwrap_or(0), install_date: item.text("InstallDate"), icon: item.text("DisplayIcon"),
                is_msi: item.number("WindowsInstaller") == Some(1),
            });
        }
    }
    found
}

/// Parts that other apps stop working without, drivers, and Prune itself.
fn is_needed_by_others(name: &str, publisher: Option<&str>) -> bool {
    let name = name.to_lowercase();
    let is_shared = ["redistributable", "runtime", "webview2", "driver"].iter().any(|word| name.contains(word));
    let is_dotnet = publisher.is_some_and(|publisher| publisher.starts_with("Microsoft")) && (name.contains(".net") || name.contains("windows sdk") || name.contains("windows software development kit"));
    is_shared || is_dotnet || name == "prune"
}

fn uninstall(entry: &Entry, places: &Places) -> Option<Uninstall> {
    if entry.is_msi {
        // The list only says how to change such an app, so the removal is built from its number.
        let is_number = entry.key.len() == 38 && entry.key.starts_with('{') && entry.key.ends_with('}') && entry.key[1..37].chars().all(|letter| letter.is_ascii_hexdigit() || letter == '-');
        return is_number.then(|| Uninstall { program: places.windows.join("System32").join("msiexec.exe"), arguments: format!("/x {}", entry.key) });
    }
    let (program, arguments) = split_command(entry.command.as_deref()?, |path| path.is_file())?;
    // These run other people's code from their arguments, so what would happen cannot be told.
    let name = program.file_stem()?.to_string_lossy().to_lowercase();
    if ["cmd", "powershell", "pwsh", "rundll32", "wscript", "cscript", "mshta", "regsvr32", "msiexec"].contains(&name.as_str()) { return None }
    Some(Uninstall { program, arguments })
}

/// `"C:\App\un.exe" /x` and `C:\My App\un.exe /x`. Without quotes the shortest program that exists would let
/// "C:\My.exe" step in, so the text is cut only right after ".exe".
pub(crate) fn split_command(command: &str, exists: impl Fn(&Path) -> bool) -> Option<(PathBuf, String)> {
    let command = command.trim();
    let (program, arguments) = if let Some(rest) = command.strip_prefix('"') { rest.split_once('"')? } else {
        // Same length in bytes, so the place is right for both.
        let end = command.to_ascii_lowercase().match_indices(".exe").map(|(at, _)| at + 4).find(|end| {
            command[*end..].chars().next().is_none_or(char::is_whitespace) && exists(Path::new(&command[..*end]))
        })?;
        command.split_at(end)
    };
    let program = PathBuf::from(program.trim());
    let is_program = program.is_absolute() && program.extension().is_some_and(|end| end.eq_ignore_ascii_case("exe")) && exists(&program);
    is_program.then(|| (program, arguments.trim().to_string()))
}

/// True for a folder that can belong to one app: not a place shared by many, nor one above it.
fn is_own_folder(folder: &Path, places: &Places) -> bool {
    let shared = [&places.home, &places.local, &places.roaming, &places.program_files, &places.program_files_x86, &places.program_data, &places.windows];
    let closed = [places.windows.clone(), places.program_data.join("Package Cache"), places.local.join("Package Cache"), places.local.join("Temp")];
    folder.is_absolute() && folder.parent().is_some_and(|parent| parent.parent().is_some())
        && std::fs::symlink_metadata(folder).is_ok_and(|meta| meta.is_dir() && !is_link(&meta))
        && !shared.into_iter().chain([&places.local.join("Programs"), &places.program_files.join("Common Files"), &places.program_files_x86.join("Common Files")]).any(|place| is_inside(place, folder))
        && !closed.iter().any(|place| is_inside(folder, place))
}

/// Folders of Windows, or of a maker with more than one app, whatever an app is called.
const RESERVED: &[&str] = &["microsoft", "google", "mozilla", "adobe", "jetbrains", "apple", "intel", "nvidia", "amd", "packages", "programs", "temp", "history",
                            "cache", "caches", "data", "local", "roaming", "publishers", "connecteddevicesplatform", "virtualstore", "windows", "npm", "yarn", "pip", "git", "docker", "python", "node", "nodejs"];

/// Only the exact name, never "starts with", so another app's files cannot match.
fn leftovers(name: &str, maker: Option<&str>, own: Option<&Path>, places: &Places) -> Vec<PathBuf> {
    let is_plain = |name: &str| name.chars().count() > 2 && !name.contains(['/', '\\', ':', '*', '?', '"', '<', '>', '|']) && !name.starts_with('.') && !name.ends_with(['.', ' ']) ;
    if !is_plain(name) || RESERVED.contains(&name.to_lowercase().as_str()) { return vec![] }
    let places = [places.local.clone(), places.roaming.clone(), places.local.with_file_name("LocalLow"), places.program_data.clone()];
    // Many apps keep theirs in a folder of their maker, which itself stays.
    let maker = maker.filter(|maker| is_plain(maker));
    places.iter().flat_map(|place| [Some(place.join(name)), maker.map(|maker| place.join(maker).join(name))]).flatten()
        // An app that lives in AppData takes its own folder along.
        .filter(|folder| own.is_none_or(|own| !is_inside(folder, own) && !is_inside(own, folder)))
        .filter(|folder| std::fs::symlink_metadata(folder).is_ok_and(|meta| meta.is_dir() && !is_link(&meta))).collect()
}

fn children(folder: &Path) -> Vec<PathBuf> { std::fs::read_dir(folder).map(|entries| entries.flatten().map(|entry| entry.path()).collect()).unwrap_or_default() }

fn made_at(path: &Path) -> Option<i64> {
    let made = std::fs::metadata(path).ok()?.created().ok()?;
    made.duration_since(UNIX_EPOCH).ok().map(|passed| passed.as_secs() as i64)
}

fn changed_at(path: &Path) -> Option<i64> {
    let changed = std::fs::symlink_metadata(path).ok()?.modified().ok()?;
    changed.duration_since(UNIX_EPOCH).ok().map(|passed| passed.as_secs() as i64)
}

/// "20260314" in seconds since 1970.
fn day(text: &str) -> Option<i64> {
    if text.len() != 8 || !text.bytes().all(|letter| letter.is_ascii_digit()) { return None }
    let (year, month, day): (i64, i64, i64) = (text[..4].parse().ok()?, text[4..6].parse().ok()?, text[6..].parse().ok()?);
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) || year < 1990 { return None }
    // Counts from 1 March, so the leap day comes last.
    let (year, month) = if month > 2 { (year, month - 3) } else { (year - 1, month + 9) };
    Some((year * 365 + year / 4 - year / 100 + year / 400 + (month * 153 + 2) / 5 + day - 1 - 719_468) * 86_400)
}

/// When Windows last saw each program opened from Start, the taskbar or Explorer. It keeps this for its own Start menu.
fn openings(places: &Places) -> HashMap<String, i64> {
    const SEEN: &str = r"Software\Microsoft\Windows\CurrentVersion\Explorer\UserAssist";
    let mut found = HashMap::new();
    for list in Key::open(Hive::User, SEEN).map(|key| key.children()).unwrap_or_default() {
        let Some(count) = Key::open(Hive::User, &format!("{SEEN}\\{list}\\Count")) else { continue };
        for (name, bytes) in count.values() {
            if let Some((program, at)) = opening(&name, &bytes, places) { found.entry(program).and_modify(|known: &mut i64| *known = at.max(*known)).or_insert(at); }
        }
    }
    found
}

/// Windows writes the names with every letter moved by 13, and folders of its own as numbers.
fn opening(name: &str, bytes: &[u8], places: &Places) -> Option<(String, i64)> {
    let turned: String = name.chars().map(|letter| match letter {
        'a'..='z' => ((letter as u8 - b'a' + 13) % 26 + b'a') as char,
        'A'..='Z' => ((letter as u8 - b'A' + 13) % 26 + b'A') as char,
        _ => letter,
    }).collect();
    let folders = [("{6D809377-6AF0-444B-8957-A3773F02200E}", &places.program_files), ("{7C5A40EF-A0FB-4BFC-874A-C0F2E0B9FA8E}", &places.program_files_x86)];
    let program = folders.iter().find_map(|(number, folder)| turned.strip_prefix(number).map(|rest| format!("{}{rest}", folder.display()))).unwrap_or(turned);
    // Tenths of microseconds since 1601.
    let ticks = u64::from_le_bytes(bytes.get(60..68)?.try_into().ok()?);
    let at = (ticks / 10_000_000) as i64 - 11_644_473_600;
    (at > 0 && program.to_lowercase().ends_with(".exe")).then(|| (key(Path::new(&program)), at))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn home(name: &str) -> (PathBuf, Places) {
        let root = std::env::temp_dir().join(format!("prune-installed-{}-{name}", std::process::id()));
        let place = |name: &str| { let path = root.join(name); std::fs::create_dir_all(&path).unwrap(); path };
        let places = Places {
            home: place("home"), local: place("home/Local"), roaming: place("home/Roaming"), program_files: place("Programs"),
            program_files_x86: place("Programs86"), program_data: place("Data"), windows: place("Windows"),
        };
        (root, places)
    }

    fn app(root: &Path, places: &Places, name: &str) -> Entry {
        let folder = places.program_files.join(name);
        std::fs::create_dir_all(&folder).unwrap();
        std::fs::write(folder.join("unins000.exe"), "x").unwrap();
        assert!(folder.starts_with(root));
        Entry { id: format!("user:{name}"), key: name.into(), name: name.into(), command: Some(format!("\"{}\" /x", folder.join("unins000.exe").display())), ..Entry::default() }
    }

    #[test]
    fn a_command_is_cut_only_after_a_program_that_exists() {
        let (root, places) = home("command");
        let folder = places.program_files.join("My App");
        std::fs::create_dir_all(&folder).unwrap();
        let program = folder.join("un.exe");
        std::fs::write(&program, "x").unwrap();
        let split = |text: String| split_command(&text, |path| path.is_file());
        assert_eq!(split(format!("{} /S now", program.display())), Some((program.clone(), "/S now".into())));
        assert_eq!(split(format!("\"{}\" /S", program.display())), Some((program.clone(), "/S".into())));
        assert_eq!(split(program.display().to_string()), Some((program, String::new())));
        assert_eq!(split(format!("{} /S", folder.join("gone.exe").display())), None);
        assert_eq!(split("un.exe /S".into()), None);
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn never_starts_a_program_that_runs_its_arguments() {
        let (root, places) = home("shell");
        let shell = places.windows.join("rundll32.exe");
        std::fs::write(&shell, "x").unwrap();
        let entry = Entry { command: Some(format!("{} a.dll,Go", shell.display())), ..Entry::default() };
        assert_eq!(uninstall(&entry, &places), None);
        let msi = Entry { key: "{01234567-89AB-CDEF-0123-456789ABCDEF}".into(), is_msi: true, ..Entry::default() };
        assert_eq!(uninstall(&msi, &places).unwrap().arguments, "/x {01234567-89AB-CDEF-0123-456789ABCDEF}");
        assert_eq!(uninstall(&Entry { key: "{01234567-89AB-CDEF-0123-456789ABCD /q}".into(), is_msi: true, ..Entry::default() }, &places), None);
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn leftovers_carry_exactly_the_name_and_belong_to_one_app() {
        let (root, places) = home("leftovers");
        for name in ["Note", "Notebook", "Google"] { std::fs::create_dir_all(places.roaming.join(name)).unwrap() }
        let of = |entries: &[Entry]| describe(entries, &places, &[], &HashMap::new()).remove(0).leftovers;
        assert_eq!(of(&[app(&root, &places, "Note")]), [places.roaming.join("Note")]);
        assert!(of(&[app(&root, &places, "Google")]).is_empty());
        // In the folder of its maker, and only its own part of that.
        for name in ["Note", "Other"] { std::fs::create_dir_all(places.program_data.join("Acme").join(name)).unwrap() }
        assert_eq!(of(&[Entry { publisher: Some("Acme".into()), ..app(&root, &places, "Note") }]), [places.roaming.join("Note"), places.program_data.join("Acme").join("Note")]);
        assert!(of(&[app(&root, &places, "Note"), Entry { id: "pc64:n".into(), ..app(&root, &places, "Note") }]).is_empty());
        for name in ["..", "a/b", r"a\b", "ab", ".git"] { assert!(leftovers(name, None, None, &places).is_empty(), "{name}") }
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn a_shared_place_is_never_the_folder_of_an_app() {
        let (root, places) = home("folder");
        let entry = |location: &Path| Entry { id: "user:x".into(), name: "Some app".into(), location: Some(location.display().to_string()), ..Entry::default() };
        let of = |location: &Path| describe(&[entry(location)], &places, &[], &HashMap::new()).remove(0).folder;
        for shared in [&places.program_files, &places.local, &root, &places.windows] { assert_eq!(of(shared), None, "{shared:?}") }
        let own = app(&root, &places, "Own");
        let apps = describe(&[own.clone(), Entry { location: Some(places.program_files.join("Own").join("Part").display().to_string()), ..app(&root, &places, "Own/Part") }], &places, &[], &HashMap::new());
        assert_eq!(apps[0].folder, None);
        assert_eq!(describe(&[own], &places, &[], &HashMap::new())[0].folder, Some(places.program_files.join("Own")));
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn rare_only_when_an_opening_would_have_been_seen() {
        let (root, places) = home("rare");
        let entry = Entry { install_date: Some("20200101".into()), ..app(&root, &places, "Old") };
        let now = crate::work::now();
        let old = describe(std::slice::from_ref(&entry), &places, &[], &HashMap::new()).remove(0);
        assert!(old.is_rare(now) && old.evidence == Some(Evidence::Installed) && old.last_sign == Some(1_577_836_800));
        let opened = HashMap::from([(key(&places.program_files.join("Old").join("old.exe")), now - 60)]);
        let used = describe(std::slice::from_ref(&entry), &places, &[], &opened).remove(0);
        assert!(!used.is_rare(now) && used.evidence == Some(Evidence::Opened));
        assert!(!InstalledApp { folder: None, ..old }.is_rare(now));
        let running = [RunningProcess { name: "old".into(), program: Some(places.program_files.join("Old").join("old.exe")), folder: None }];
        let open = describe(&[entry], &places, &running, &HashMap::new()).remove(0);
        assert!(open.is_running && open.blocker.is_none() && !open.is_rare(now));
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn reads_what_windows_noted_about_openings() {
        let (root, places) = home("openings");
        let mut bytes = vec![0u8; 72];
        bytes[60..68].copy_from_slice(&((1_700_000_000u64 + 11_644_473_600) * 10_000_000).to_le_bytes());
        let (program, at) = opening(r"{6Q809377-6NS0-444O-8957-N3773S02200R}\Ncc\ncc.rkr", &bytes, &places).unwrap();
        assert_eq!(at, 1_700_000_000);
        assert!(program.to_lowercase().replace('\\', "/").ends_with("programs/app/app.exe"));
        assert_eq!(opening("HRZR_PGYFRFFVBA", &bytes, &places), None);
        std::fs::remove_dir_all(root).unwrap();
    }

    #[test]
    fn hides_what_other_apps_need() {
        assert!(is_needed_by_others("Microsoft Visual C++ 2022 Redistributable (x64)", None));
        assert!(is_needed_by_others("Microsoft .NET SDK 9.0", Some("Microsoft Corporation")));
        assert!(!is_needed_by_others("Paint.NET", Some("dotPDN LLC")));
    }
}
