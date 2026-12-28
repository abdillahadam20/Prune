//! The only folders Prune may ever clean. Windows keeps caches next to real data, so this is a fixed
//! list and not a search. Screens name a cache by its id; no path ever comes from outside.

use crate::folder_size::FolderSize;
use crate::paths::is_link;
use crate::processes::{is_busy, RunningProcess};
use serde::Serialize;
use std::path::{Path, PathBuf};
use std::time::{Duration, SystemTime};

/// Where Windows or Linux keeps things for this user. Tests put their own folders here.
/// On Linux `local` is ~/.cache and `roaming` ~/.config, which hold the same kinds of things.
#[derive(Clone, Debug)]
pub struct Places { pub home: PathBuf, pub local: PathBuf, pub roaming: PathBuf, pub temp: PathBuf }

impl Places {
    pub fn of_this_user() -> Option<Places> {
        let home = std::env::home_dir()?;
        if cfg!(target_os = "linux") {
            let folder = |name: &str, usual: &str| std::env::var_os(name).map(PathBuf::from).filter(|path| path.is_absolute()).unwrap_or_else(|| home.join(usual));
            // /tmp belongs to everyone, holds what running programs need, and Linux empties it by itself.
            return Some(Places { local: folder("XDG_CACHE_HOME", ".cache"), roaming: folder("XDG_CONFIG_HOME", ".config"), temp: home.join(".cache").join("no-temp"), home });
        }
        let local = std::env::var_os("LOCALAPPDATA").map_or_else(|| home.join("AppData").join("Local"), PathBuf::from);
        let roaming = std::env::var_os("APPDATA").map_or_else(|| home.join("AppData").join("Roaming"), PathBuf::from);
        // Not %TEMP%: that can point anywhere.
        let temp = local.join("Temp");
        Some(Places { home, local, roaming, temp })
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
enum Root { Home, Local, Roaming }

#[derive(Debug, PartialEq)]
enum Kind {
    /// Everything in one folder of a developer tool.
    Tool(Root, &'static [&'static str]),
    Temp,
    /// The cache folders of a browser or an Electron app. With profiles, each profile has its own.
    App { program: &'static str, root: Root, folder: &'static [&'static str], has_profiles: bool, caches: &'static [&'static str] },
}

#[derive(Debug, PartialEq)]
pub struct Cache { pub id: &'static str, pub name: &'static str, kind: Kind }

const CHROMIUM: &[&str] = &["Cache", "Code Cache", "GPUCache"];

const fn browser(id: &'static str, name: &'static str, program: &'static str, folder: &'static [&'static str]) -> Cache {
    Cache { id, name, kind: Kind::App { program, root: Root::Local, folder, has_profiles: true, caches: CHROMIUM } }
}

const fn electron(id: &'static str, name: &'static str, program: &'static str, folder: &'static [&'static str]) -> Cache {
    Cache { id, name, kind: Kind::App { program, root: Root::Roaming, folder, has_profiles: false, caches: CHROMIUM } }
}

const fn firefox(id: &'static str, name: &'static str, root: Root, folder: &'static [&'static str]) -> Cache {
    Cache { id, name, kind: Kind::App { program: "firefox", root, folder, has_profiles: true, caches: &["cache2"] } }
}

pub static ALL: &[Cache] = if cfg!(target_os = "linux") { ON_LINUX } else { ON_WINDOWS };

const ON_LINUX: &[Cache] = &[
    Cache { id: "npm", name: "npm", kind: Kind::Tool(Root::Home, &[".npm", "_cacache"]) },
    Cache { id: "pnpm", name: "pnpm", kind: Kind::Tool(Root::Home, &[".local", "share", "pnpm", "store"]) },
    Cache { id: "gradle", name: "Gradle", kind: Kind::Tool(Root::Home, &[".gradle", "caches"]) },
    browser("chrome", "Google Chrome", "chrome", &["google-chrome"]),
    browser("chromium", "Chromium", "chromium", &["chromium"]),
    browser("edge", "Microsoft Edge", "msedge", &["microsoft-edge"]),
    browser("brave", "Brave", "brave", &["BraveSoftware", "Brave-Browser"]),
    firefox("firefox", "Firefox", Root::Local, &["mozilla", "firefox"]),
    // Ubuntu's own Firefox is a snap, which keeps everything in a folder of its own.
    firefox("firefox-snap", "Firefox (snap)", Root::Home, &["snap", "firefox", "common", ".cache", "mozilla", "firefox"]),
    electron("vscode", "Visual Studio Code", "code", &["Code"]),
    electron("cursor", "Cursor", "cursor", &["Cursor"]),
    electron("slack", "Slack", "slack", &["Slack"]),
    electron("discord", "Discord", "discord", &["discord"]),
    electron("postman", "Postman", "postman", &["Postman"]),
];

const ON_WINDOWS: &[Cache] = &[
    Cache { id: "temp", name: "Temp", kind: Kind::Temp },
    Cache { id: "npm", name: "npm", kind: Kind::Tool(Root::Local, &["npm-cache", "_cacache"]) },
    Cache { id: "pnpm", name: "pnpm", kind: Kind::Tool(Root::Local, &["pnpm", "store"]) },
    Cache { id: "gradle", name: "Gradle", kind: Kind::Tool(Root::Home, &[".gradle", "caches"]) },
    browser("chrome", "Google Chrome", "chrome", &["Google", "Chrome", "User Data"]),
    browser("edge", "Microsoft Edge", "msedge", &["Microsoft", "Edge", "User Data"]),
    browser("brave", "Brave", "brave", &["BraveSoftware", "Brave-Browser", "User Data"]),
    firefox("firefox", "Firefox", Root::Local, &["Mozilla", "Firefox", "Profiles"]),
    electron("vscode", "Visual Studio Code", "code", &["Code"]),
    electron("cursor", "Cursor", "cursor", &["Cursor"]),
    electron("slack", "Slack", "slack", &["Slack"]),
    electron("discord", "Discord", "discord", &["discord"]),
    electron("figma", "Figma", "figma", &["Figma", "DesktopProfile"]),
    electron("postman", "Postman", "postman", &["Postman"]),
    electron("notion", "Notion", "notion", &["Notion"]),
];

pub fn find(id: &str) -> Option<&'static Cache> { ALL.iter().find(|cache| cache.id == id) }

/// As long as Windows' own Disk Cleanup waits.
const TEMP_AGE: Duration = Duration::from_secs(7 * 24 * 3600);

impl Cache {
    /// Belongs to a developer tool, not to an app or Windows.
    pub fn is_tool(&self) -> bool { matches!(self.kind, Kind::Tool(..)) }

    /// Where it lives, to show on screen.
    pub fn place(&self, places: &Places) -> PathBuf {
        let (root, folder) = match &self.kind {
            Kind::Temp => return places.temp.clone(),
            Kind::Tool(root, folder) | Kind::App { root, folder, .. } => (root, folder),
        };
        folder.iter().fold(root.of(places).to_path_buf(), |path, part| path.join(part))
    }

    /// What may be removed right now; empty while the tool or app is at work.
    pub fn contents(&self, places: &Places, processes: &[RunningProcess]) -> Vec<PathBuf> {
        match &self.kind {
            Kind::Tool(root, folder) => {
                let root = root.of(places);
                // A Gradle daemon works from .gradle and breaks when its cache disappears.
                if *folder.first().unwrap_or(&"") == ".gradle" && is_busy(&root.join(".gradle"), processes) { return vec![] }
                reach(root, folder).map_or(vec![], |folder| children(&folder))
            }
            Kind::Temp => {
                let Some(folder) = reach(&places.temp, &[]) else { return vec![] };
                let limit = SystemTime::now() - TEMP_AGE;
                children(&folder).into_iter().filter(|child| is_older(child, limit) && !is_busy(child, processes)).collect()
            }
            Kind::App { program, root, folder, has_profiles, caches } => {
                if processes.iter().any(|process| process.is_named(program)) { return vec![] }
                let Some(base) = reach(root.of(places), folder) else { return vec![] };
                let homes = if *has_profiles { children(&base) } else { vec![base] };
                homes.iter().flat_map(|home| caches.iter().filter_map(|name| reach(home, &[name]))).flat_map(|cache| children(&cache)).collect()
            }
        }
    }
}

/// One file or folder that cleaning a cache would remove.
#[derive(Debug, PartialEq, Serialize)]
pub struct Entry { pub name: String, pub bytes: i64 }

impl Cache {
    /// The biggest first. Only what would go now, so it adds up to what the Clean screen says.
    pub fn entries(&self, places: &Places, processes: &[RunningProcess]) -> Vec<Entry> {
        let place = self.place(places);
        let mut found: Vec<Entry> = self.contents(places, processes).iter().map(|path| Entry {
            name: path.strip_prefix(&place).unwrap_or(path).to_string_lossy().into_owned(),
            bytes: FolderSize::measure(path).freeable(),
        }).filter(|entry| entry.bytes > 0).collect();
        found.sort_by(|a, b| b.bytes.cmp(&a.bytes).then_with(|| a.name.cmp(&b.name)));
        found
    }
}

impl Root {
    fn of(self, places: &Places) -> &Path {
        match self { Root::Home => &places.home, Root::Local => &places.local, Root::Roaming => &places.roaming }
    }
}

/// The folder at the end, unless it or anything on the way there leads somewhere else.
fn reach(root: &Path, parts: &[&str]) -> Option<PathBuf> {
    let is_plain = |path: &Path| std::fs::symlink_metadata(path).is_ok_and(|meta| meta.is_dir() && !is_link(&meta));
    let mut path = root.to_path_buf();
    if !is_plain(&path) { return None }
    for part in parts {
        path.push(part);
        if !is_plain(&path) { return None }
    }
    Some(path)
}

/// Without links: removing one is safe, but nothing is won and someone may have made it on purpose.
fn children(folder: &Path) -> Vec<PathBuf> {
    let Ok(entries) = std::fs::read_dir(folder) else { return vec![] };
    entries.flatten().filter(|entry| entry.metadata().is_ok_and(|meta| !is_link(&meta))).map(|entry| entry.path()).collect()
}

/// A folder is as new as the newest thing directly in it. Unknown counts as new.
fn is_older(path: &Path, limit: SystemTime) -> bool {
    let is_old = |path: &Path| std::fs::symlink_metadata(path).and_then(|meta| meta.modified()).is_ok_and(|date| date < limit);
    is_old(path) && (!path.is_dir() || std::fs::read_dir(path).is_ok_and(|mut entries| entries.all(|entry| entry.is_ok_and(|entry| is_old(&entry.path())))))
}
