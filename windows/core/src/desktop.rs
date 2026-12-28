//! The launchers of a Linux desktop: small text files that say an app's name, program and icon. Only reads, and starts nothing.

use crate::icons::IconSource;
use crate::processes::RunningProcess;
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};

/// One launcher, such as /usr/share/applications/firefox.desktop.
#[derive(Clone, Debug, Default, PartialEq)]
pub(crate) struct Launcher {
    /// "firefox": what the desktop calls the app.
    pub id: String,
    pub file: PathBuf,
    pub name: String,
    pub command: String,
    pub icon: Option<String>,
    /// Not meant for a menu, such as a part of the desktop itself.
    pub is_hidden: bool,
    /// Switched off or removed by the user.
    pub is_off: bool,
    pub only_in: Vec<String>,
    pub not_in: Vec<String>,
}

impl Launcher {
    pub fn read(file: &Path) -> Option<Launcher> {
        let name = file.file_name()?.to_str()?.strip_suffix(".desktop")?;
        Self::parse(name, file, &std::fs::read_to_string(file).ok()?, &languages())
    }

    fn parse(id: &str, file: &Path, text: &str, languages: &[String]) -> Option<Launcher> {
        // Only the first part is about the app. After it come its actions, such as "New window".
        let own = text.lines().map(str::trim).skip_while(|line| *line != "[Desktop Entry]").skip(1).take_while(|line| !line.starts_with('['));
        let values: HashMap<&str, &str> = own.filter(|line| !line.starts_with('#')).filter_map(|line| line.split_once('=')).map(|(name, value)| (name.trim(), value.trim())).collect();
        let is = |name: &str, answer: &str| values.get(name).is_some_and(|value| value.eq_ignore_ascii_case(answer));
        let list = |name: &str| values.get(name).map(|value| value.split(';').filter(|part| !part.is_empty()).map(String::from).collect()).unwrap_or_default();
        if !values.get("Type").is_none_or(|kind| *kind == "Application") { return None }
        let translated = languages.iter().find_map(|language| values.get(format!("Name[{language}]").as_str()));
        Some(Launcher {
            id: id.into(), file: file.into(), name: (*translated.or(values.get("Name"))?).to_string(), command: values.get("Exec").map(|text| text.to_string()).unwrap_or_default(),
            icon: values.get("Icon").filter(|icon| !icon.is_empty()).map(|icon| icon.to_string()),
            is_hidden: is("NoDisplay", "true"), is_off: is("Hidden", "true") || is("X-GNOME-Autostart-enabled", "false"),
            only_in: list("OnlyShowIn"), not_in: list("NotShowIn"),
        })
    }

    /// The program it starts, with links followed. None for one that only starts another, such as `flatpak run`.
    pub fn program(&self) -> Option<PathBuf> {
        let words = words(&self.command);
        let first = words.iter().find(|word| *word != "env" && !word.ends_with("/env") && !word.contains('='))?;
        let found = in_path(first)?;
        let found = std::fs::canonicalize(&found).unwrap_or(found);
        let name = found.file_name()?.to_string_lossy().into_owned();
        let is_other = ["flatpak", "snap", "sh", "bash", "dash", "python", "perl", "java", "gjs", "node", "electron", "wine", "pkexec", "sudo", "gapplication", "dbus-launch"].iter()
            .any(|other| name.strip_prefix(other).is_some_and(|rest| rest.bytes().all(|byte| byte.is_ascii_digit() || byte == b'.')));
        (!is_other).then_some(found)
    }

    /// The same app, seen from a program that runs. A launcher often starts a script that lies beside the real program.
    pub fn started(&self, program: &Path, running: &Path) -> bool {
        const SHARED: &[&str] = &["/usr/bin", "/bin", "/usr/local/bin", "/usr/sbin", "/sbin", "/usr/libexec", "/usr/lib", "/usr/games", "/opt"];
        program == running || program.parent() == running.parent() && program.parent().is_some_and(|folder| !SHARED.contains(&folder.to_string_lossy().as_ref()) && !folder.ends_with("bin"))
    }

    fn is_for(&self, desktops: &[String]) -> bool {
        let has = |list: &[String]| list.iter().any(|one| desktops.iter().any(|desktop| desktop.eq_ignore_ascii_case(one)));
        (self.only_in.is_empty() || has(&self.only_in)) && !has(&self.not_in)
    }

    pub fn picture(&self) -> Option<IconSource> { picture(self.icon.as_deref()?, &data_folders()) }
}

/// "id_ID" and "id", as in "Name[id]=".
fn languages() -> Vec<String> {
    let whole = ["LC_ALL", "LC_MESSAGES", "LANG"].iter().filter_map(|name| std::env::var(name).ok()).find(|text| !text.is_empty()).unwrap_or_default();
    let whole = whole.split(['.', '@']).next().unwrap_or_default().to_string();
    let short = whole.split('_').next().unwrap_or_default().to_string();
    if whole.is_empty() || whole == "C" { vec![] } else { vec![whole, short] }
}

/// Where launchers and icons are, the user's own first.
pub(crate) fn data_folders() -> Vec<PathBuf> {
    let home = std::env::home_dir();
    let own = std::env::var_os("XDG_DATA_HOME").map(PathBuf::from).or_else(|| home.as_ref().map(|home| home.join(".local/share")));
    let shared = std::env::var_os("XDG_DATA_DIRS").filter(|text| !text.is_empty()).unwrap_or_else(|| "/usr/local/share:/usr/share".into());
    let mut found: Vec<PathBuf> = own.into_iter().chain(std::env::split_paths(&shared))
        .chain(home.map(|home| home.join(".local/share/flatpak/exports/share")))
        .chain(["/var/lib/flatpak/exports/share", "/var/lib/snapd/desktop", "/usr/local/share", "/usr/share"].map(PathBuf::from)).filter(|path| path.is_absolute()).collect();
    let mut seen = HashSet::new();
    found.retain(|path| seen.insert(path.clone()));
    found
}

/// Every app in the menu, each once. The first folder wins, because that is how a user changes one.
pub(crate) fn launchers() -> Vec<Launcher> { launchers_in(&data_folders().into_iter().map(|folder| folder.join("applications")).collect::<Vec<_>>()) }

fn launchers_in(folders: &[PathBuf]) -> Vec<Launcher> {
    let mut seen = HashSet::new();
    let mut found: Vec<Launcher> = folders.iter().flat_map(|folder| files(folder)).filter_map(|file| Launcher::read(&file)).filter(|launcher| seen.insert(launcher.id.clone())).collect();
    found.retain(|launcher| !launcher.is_off);
    found
}

/// What starts together with the desktop. A file of the user's own replaces the one for everyone with the same name.
/// The flag says "for everyone".
pub(crate) fn autostart() -> Vec<(Launcher, bool)> {
    let own = std::env::var_os("XDG_CONFIG_HOME").map(PathBuf::from).or_else(|| Some(std::env::home_dir()?.join(".config"))).map(|folder| folder.join("autostart"));
    let desktops: Vec<String> = std::env::var("XDG_CURRENT_DESKTOP").unwrap_or_default().split(':').filter(|name| !name.is_empty()).map(String::from).collect();
    autostart_in(own.as_deref(), Path::new("/etc/xdg/autostart"), &desktops)
}

fn autostart_in(own: Option<&Path>, everyone: &Path, desktops: &[String]) -> Vec<(Launcher, bool)> {
    let mut seen = HashSet::new();
    own.map(|folder| (folder, false)).into_iter().chain([(everyone, true)]).flat_map(|(folder, is_everyone)| files(folder).into_iter().map(move |file| (file, is_everyone)))
        .filter_map(|(file, is_everyone)| Some((Launcher::read(&file)?, is_everyone)))
        .filter(|(launcher, _)| seen.insert(launcher.id.clone()))
        // Parts of the desktop itself carry NoDisplay. People cannot do anything with those.
        .filter(|(launcher, is_everyone)| launcher.is_for(desktops) && !(*is_everyone && launcher.is_hidden)).collect()
}

fn files(folder: &Path) -> Vec<PathBuf> {
    let mut found: Vec<PathBuf> = std::fs::read_dir(folder).into_iter().flatten().flatten().map(|entry| entry.path()).filter(|path| path.extension().is_some_and(|end| end == "desktop")).collect();
    found.sort();
    found
}

/// Splits a command the way launchers are written: spaces part the words, except between double quotes.
pub(crate) fn words(command: &str) -> Vec<String> {
    let (mut found, mut word, mut is_quoted, mut has_word) = (vec![], String::new(), false, false);
    let mut letters = command.chars();
    while let Some(letter) = letters.next() {
        match letter {
            '"' => { is_quoted = !is_quoted; has_word = true }
            '\\' if is_quoted => word.extend(letters.next()),
            ' ' | '\t' if !is_quoted => { if has_word { found.push(std::mem::take(&mut word)) } has_word = false }
            _ => { word.push(letter); has_word = true }
        }
    }
    if has_word { found.push(word) }
    found
}

/// The full path of a program, as the desktop itself would find it. Never the current folder.
pub(crate) fn in_path(program: &str) -> Option<PathBuf> {
    let path = Path::new(program);
    if path.is_absolute() { return path.is_file().then(|| path.into()) }
    if program.is_empty() || program.contains('/') { return None }
    std::env::split_paths(&std::env::var_os("PATH")?).filter(|folder| folder.is_absolute()).map(|folder| folder.join(program)).find(|path| path.is_file())
}

/// An icon by name, big enough to stay sharp. A picture of dots first, because those are drawn fastest.
fn picture(icon: &str, folders: &[PathBuf]) -> Option<IconSource> {
    let source = |file: PathBuf| file.is_file().then_some(IconSource { file, index: 0 });
    let is_picture = |path: &Path| path.extension().is_some_and(|end| end == "png" || end == "svg");
    if Path::new(icon).is_absolute() { return source(icon.into()).filter(|found| is_picture(&found.file)) }
    if icon.contains('/') { return None }
    let icon = icon.strip_suffix(".png").or_else(|| icon.strip_suffix(".svg")).unwrap_or(icon);
    let sizes = ["128x128", "96x96", "64x64", "256x256", "512x512"].map(|size| format!("icons/hicolor/{size}/apps/{icon}.png"));
    let rest = [format!("icons/hicolor/scalable/apps/{icon}.svg"), format!("icons/hicolor/48x48/apps/{icon}.png"), format!("pixmaps/{icon}.png"), format!("pixmaps/{icon}.svg")];
    sizes.iter().chain(&rest).find_map(|place| folders.iter().find_map(|folder| source(folder.join(place))))
}

/// True while a program of this app runs.
pub(crate) fn is_running(launcher: &Launcher, processes: &[RunningProcess]) -> bool {
    launcher.program().is_some_and(|program| processes.iter().filter_map(|process| process.program.as_ref()).any(|running| launcher.started(&program, running)))
}

/// The user's Desktop, Documents and Downloads. Their names follow the language: on an Indonesian desktop Downloads is "Unduhan".
pub(crate) fn own_folder(name: &str, usual: &str, home: &Path) -> PathBuf {
    let settings = std::env::var_os("XDG_CONFIG_HOME").map_or_else(|| home.join(".config"), PathBuf::from).join("user-dirs.dirs");
    std::fs::read_to_string(settings).ok().and_then(|text| own_folder_in(&text, name, home)).unwrap_or_else(|| home.join(usual))
}

fn own_folder_in(text: &str, name: &str, home: &Path) -> Option<PathBuf> {
    let value = text.lines().find_map(|line| line.trim().strip_prefix(name)?.strip_prefix('='))?.trim().trim_matches('"');
    let path = value.strip_prefix("$HOME").map_or_else(|| PathBuf::from(value), |rest| home.join(rest.trim_start_matches('/')));
    // The home folder itself stands for "there is none".
    (path.is_absolute() && path != home && path.components().count() > home.components().count().min(2)).then_some(path)
}

#[cfg(test)]
mod tests {
    use super::*;

    const CHROME: &str = "#!/usr/bin/env xdg-open\n[Desktop Entry]\nVersion=1.0\nName=Google Chrome\nName[id]=Peramban Chrome\nExec=/usr/bin/google-chrome-stable %U\nIcon=google-chrome\nType=Application\n\n[Desktop Action new-window]\nName=New Window\nExec=evil\n";

    #[test]
    fn reads_a_launcher_and_not_its_actions() {
        let read = |text: &str, languages: &[&str]| Launcher::parse("x", Path::new("/x.desktop"), text, &languages.iter().map(|one| one.to_string()).collect::<Vec<_>>());
        let chrome = read(CHROME, &["id_ID", "id"]).unwrap();
        assert_eq!((chrome.name.as_str(), chrome.command.as_str(), chrome.icon.as_deref()), ("Peramban Chrome", "/usr/bin/google-chrome-stable %U", Some("google-chrome")));
        assert_eq!(read(CHROME, &[]).unwrap().name, "Google Chrome");
        assert!(read("[Desktop Entry]\nType=Link\nName=A\nURL=https://a", &[]).is_none() && read("Name=A", &[]).is_none());
        let hidden = read("[Desktop Entry]\nName=A\nNoDisplay=true\nX-GNOME-Autostart-enabled=false\nOnlyShowIn=GNOME;Unity;", &[]).unwrap();
        assert!(hidden.is_hidden && hidden.is_off && hidden.is_for(&["ubuntu".into(), "gnome".into()]) && !hidden.is_for(&["KDE".into()]));
    }

    #[test]
    fn splits_a_command_into_words() {
        assert_eq!(words(r#""/opt/My App/run me" --flag "a \"b\"" %U"#), ["/opt/My App/run me", "--flag", "a \"b\"", "%U"]);
        assert_eq!(words("  env A=1 code "), ["env", "A=1", "code"]);
        assert!(words("").is_empty() && in_path("../sh").is_none() && in_path("").is_none());
    }

    #[test]
    fn knows_the_program_beside_a_launchers_script() {
        let any = Launcher::default();
        assert!(any.started(Path::new("/opt/google/chrome/google-chrome"), Path::new("/opt/google/chrome/chrome")));
        assert!(!any.started(Path::new("/usr/bin/gedit"), Path::new("/usr/bin/node")) && any.started(Path::new("/usr/bin/gedit"), Path::new("/usr/bin/gedit")));
    }

    #[test]
    fn follows_the_users_own_files_and_folders() {
        let root = std::env::temp_dir().join(format!("prune-desktop-{}", std::process::id()));
        let write = |path: &str, text: &str| { let path = root.join(path); std::fs::create_dir_all(path.parent().unwrap()).unwrap(); std::fs::write(path, text).unwrap() };
        let entry = |name: &str, more: &str| format!("[Desktop Entry]\nName={name}\nExec=true\n{more}\n");
        write("own/slack.desktop", &entry("Slack", "Hidden=true"));
        write("all/slack.desktop", &entry("Slack", ""));
        write("all/part.desktop", &entry("Part of the desktop", "NoDisplay=true"));
        write("all/sync.desktop", &entry("Sync", ""));
        let found = autostart_in(Some(&root.join("own")), &root.join("all"), &[]);
        assert_eq!(found.iter().map(|(one, everyone)| (one.name.as_str(), one.is_off, *everyone)).collect::<Vec<_>>(), [("Slack", true, false), ("Sync", false, true)]);
        // Switched off in the user's own folder, so it is not an app any more.
        assert_eq!(launchers_in(&[root.join("own"), root.join("all")]).iter().map(|one| one.id.as_str()).collect::<Vec<_>>(), ["part", "sync"]);

        write("share/icons/hicolor/scalable/apps/a.svg", "x");
        write("share/pixmaps/b.png", "x");
        let icon = |name: &str| picture(name, &[root.join("share")]).map(|found| found.file);
        assert_eq!((icon("a"), icon("b.png"), icon("c"), icon("../b")), (Some(root.join("share/icons/hicolor/scalable/apps/a.svg")), Some(root.join("share/pixmaps/b.png")), None, None));

        let home = Path::new("/home/dina");
        let text = "# comment\nXDG_DOWNLOAD_DIR=\"$HOME/Unduhan\"\nXDG_DESKTOP_DIR=\"$HOME/\"\nXDG_DOCUMENTS_DIR=\"/data/Dokumen\"\n";
        assert_eq!(own_folder_in(text, "XDG_DOWNLOAD_DIR", home), Some("/home/dina/Unduhan".into()));
        assert_eq!(own_folder_in(text, "XDG_DESKTOP_DIR", home), None);
        assert_eq!(own_folder_in(text, "XDG_DOCUMENTS_DIR", home), Some("/data/Dokumen".into()));
        std::fs::remove_dir_all(&root).unwrap();
    }
}
