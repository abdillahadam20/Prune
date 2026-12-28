//! How much room an app of Linux takes, from what its package says. Only reads.

use crate::desktop::Launcher;
use crate::folder_size::FolderSize;
use std::collections::HashMap;
use std::path::{Path, PathBuf};

/// Debian, Ubuntu and Mint note which package a launcher came from. Snaps and Flatpaks are found by name.
pub(crate) struct Sizes { by_launcher: HashMap<PathBuf, i64> }

pub(crate) fn sizes() -> Sizes {
    let status = std::fs::read_to_string("/var/lib/dpkg/status").unwrap_or_default();
    Sizes { by_launcher: by_launcher(&installed(&status), Path::new("/var/lib/dpkg/info")) }
}

impl Sizes {
    /// Zero when nothing tells.
    pub fn of(&self, launcher: &Launcher) -> i64 {
        let file = &launcher.file;
        if let Some(bytes) = self.by_launcher.get(file) { return *bytes }
        if file.starts_with("/var/lib/snapd") {
            let Some((snap, _)) = launcher.id.split_once('_') else { return 0 };
            // The newest one; an older one is kept beside it for going back.
            return std::fs::read_dir("/var/lib/snapd/snaps").into_iter().flatten().flatten()
                .filter(|entry| entry.file_name().to_string_lossy().rsplit_once('_').is_some_and(|(name, _)| name == snap))
                .filter_map(|entry| entry.metadata().ok()).map(|meta| meta.len() as i64).max().unwrap_or(0);
        }
        let flatpak = file.ancestors().find(|folder| folder.ends_with("flatpak"));
        flatpak.map_or(0, |folder| FolderSize::measure(&folder.join("app").join(&launcher.id)).total())
    }
}

/// Bytes by package name, from dpkg's list.
fn installed(status: &str) -> HashMap<String, i64> {
    status.split("\n\n").filter_map(|package| {
        let of = |name: &str| package.lines().find_map(|line| line.strip_prefix(name)?.strip_prefix(':')).map(str::trim);
        if !of("Status")?.ends_with(" installed") { return None }
        Some((of("Package")?.to_string(), of("Installed-Size")?.parse::<i64>().ok()? * 1024))
    }).collect()
}

/// Each package has a list of its files. Only the launchers in it matter.
fn by_launcher(packages: &HashMap<String, i64>, lists: &Path) -> HashMap<PathBuf, i64> {
    let mut found = HashMap::new();
    for entry in std::fs::read_dir(lists).into_iter().flatten().flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        let Some(package) = name.strip_suffix(".list") else { continue };
        // "libfoo:amd64.list" belongs to libfoo.
        let Some(bytes) = packages.get(package.split(':').next().unwrap_or(package)) else { continue };
        let Ok(files) = std::fs::read_to_string(entry.path()) else { continue };
        found.extend(files.lines().filter(|file| file.ends_with(".desktop") && file.contains("/applications/")).map(|file| (PathBuf::from(file), *bytes)));
    }
    found
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_launcher_leads_to_the_size_of_its_package() {
        let root = std::env::temp_dir().join(format!("prune-packages-{}", std::process::id()));
        std::fs::create_dir_all(&root).unwrap();
        std::fs::write(root.join("gimp:amd64.list"), "/.\n/usr/bin/gimp\n/usr/share/applications/gimp.desktop\n").unwrap();
        std::fs::write(root.join("old.list"), "/usr/share/applications/old.desktop\n").unwrap();
        let status = "Package: gimp\nStatus: install ok installed\nInstalled-Size: 2048\nDescription: a\n b\n\nPackage: old\nStatus: deinstall ok config-files\nInstalled-Size: 9\n";
        let sizes = Sizes { by_launcher: by_launcher(&installed(status), &root) };
        let of = |file: &str| sizes.of(&Launcher { id: "x".into(), file: file.into(), ..Launcher::default() });
        assert_eq!((of("/usr/share/applications/gimp.desktop"), of("/usr/share/applications/old.desktop")), (2 * 1_048_576, 0));
        std::fs::remove_dir_all(&root).unwrap();
    }
}
