//! What Linux tells in /proc and /sys. Reading a text is apart from fetching it, so the tests run on any computer.
//! Only reads.

use std::collections::{BTreeSet, HashMap, HashSet};
use std::os::unix::ffi::OsStrExt;
use std::path::{Path, PathBuf};

/// Memory and swap in bytes, from /proc/meminfo.
#[derive(Debug, PartialEq)]
pub(crate) struct Memory { pub total: i64, pub available: i64, pub swap_total: i64, pub swap_free: i64 }

pub(crate) fn memory(text: &str) -> Option<Memory> {
    let of = |name: &str| text.lines().find_map(|line| line.strip_prefix(name)?.strip_prefix(':')?.split_whitespace().next()?.parse::<i64>().ok()).map(|kilobytes| kilobytes * 1024);
    Some(Memory { total: of("MemTotal")?, available: of("MemAvailable")?, swap_total: of("SwapTotal").unwrap_or(0), swap_free: of("SwapFree").unwrap_or(0) })
}

/// Busy and total time of all cores together, from the first line of /proc/stat.
pub(crate) fn processor_time(text: &str) -> Option<(u64, u64)> {
    let times: Vec<u64> = text.lines().next()?.strip_prefix("cpu ")?.split_whitespace().map_while(|word| word.parse().ok()).collect();
    // user nice system idle iowait irq softirq steal; the guest times after that are already in "user".
    let total: u64 = times.iter().take(8).sum();
    let idle = times.get(3)? + times.get(4).unwrap_or(&0);
    Some((total.saturating_sub(idle), total))
}

/// Something mounted, from /proc/self/mountinfo.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Mount { pub place: PathBuf, pub kind: String, pub source: String }

/// None when it cannot be read. Whoever deletes must then stop: unknown is not "nothing is mounted here".
pub(crate) fn mounts() -> Option<Vec<Mount>> { std::fs::read_to_string("/proc/self/mountinfo").ok().map(|text| read_mounts(&text)) }

fn read_mounts(text: &str) -> Vec<Mount> {
    text.lines().filter_map(|line| {
        let (first, second) = line.split_once(" - ")?;
        let mut second = second.split(' ');
        Some(Mount { place: plain(first.split(' ').nth(4)?).into(), kind: second.next()?.into(), source: plain(second.next()?) })
    }).collect()
}

/// The kernel writes a space in a path as "\040".
fn plain(text: &str) -> String { [("\\040", " "), ("\\011", "\t"), ("\\012", "\n"), ("\\134", "\\")].iter().fold(text.to_string(), |text, (from, to)| text.replace(from, to)) }

/// Another disk, a network folder or a phone sits somewhere in this folder. Deleting it would delete what is on there.
pub(crate) fn holds_mount(folder: &Path, mounts: &[Mount]) -> bool { mounts.iter().any(|mount| mount.place.starts_with(folder)) }

/// Every file and folder that a program of this user holds open, works in or has loaded.
/// None when /proc cannot be read. Programs of other users do not show theirs.
pub(crate) fn open_paths() -> Option<HashSet<PathBuf>> {
    let mut found = HashSet::new();
    let mut is_known = false;
    for process in std::fs::read_dir("/proc").ok()?.flatten().filter(|entry| entry.file_name().as_bytes().first().is_some_and(u8::is_ascii_digit)) {
        let folder = process.path();
        for link in ["cwd", "exe"] { if let Ok(path) = std::fs::read_link(folder.join(link)) { found.insert(path); is_known = true } }
        for file in std::fs::read_dir(folder.join("fd")).into_iter().flatten().flatten() {
            if let Some(path) = std::fs::read_link(file.path()).ok().filter(|path| path.is_absolute()) { found.insert(path); }
        }
        // A database or a library can be loaded without an open file.
        if let Ok(maps) = std::fs::read_to_string(folder.join("maps")) { found.extend(loaded(&maps)) }
    }
    is_known.then_some(found)
}

fn loaded(maps: &str) -> impl Iterator<Item = PathBuf> + '_ { maps.lines().filter_map(|line| line.find('/').map(|at| PathBuf::from(&line[at..]))) }

/// The number of each socket that waits for visitors, with its port, from /proc/net/tcp or tcp6.
pub(crate) fn listening(text: &str) -> HashMap<u64, u16> {
    const LISTEN: &str = "0A";
    text.lines().skip(1).filter_map(|line| {
        let words: Vec<&str> = line.split_whitespace().collect();
        if *words.get(3)? != LISTEN { return None }
        Some((words.get(9)?.parse().ok()?, u16::from_str_radix(words.get(1)?.rsplit_once(':')?.1, 16).ok()?))
    }).collect()
}

/// The ports each program waits on.
pub(crate) fn ports() -> HashMap<u32, BTreeSet<u16>> {
    let sockets: HashMap<u64, u16> = ["/proc/net/tcp", "/proc/net/tcp6"].iter().filter_map(|path| std::fs::read_to_string(path).ok()).flat_map(|text| listening(&text)).collect();
    let mut found: HashMap<u32, BTreeSet<u16>> = HashMap::new();
    if sockets.is_empty() { return found }
    for process in std::fs::read_dir("/proc").into_iter().flatten().flatten() {
        let Some(pid) = process.file_name().to_str().and_then(|name| name.parse().ok()) else { continue };
        for file in std::fs::read_dir(process.path().join("fd")).into_iter().flatten().flatten() {
            let port = std::fs::read_link(file.path()).ok().and_then(|link| sockets.get(&link.to_str()?.strip_prefix("socket:[")?.strip_suffix(']')?.parse().ok()?).copied());
            if let Some(port) = port { found.entry(pid).or_default().insert(port); }
        }
    }
    found
}

/// Which app a process belongs to: the desktop starts every app in a group named after it, in /proc/<pid>/cgroup.
/// "app-gnome-org.gnome.Nautilus-4321.scope" is org.gnome.Nautilus.
pub(crate) fn app_of(cgroup: &str) -> Option<String> {
    let group = cgroup.lines().find_map(|line| line.strip_prefix("0::"))?.rsplit('/').next()?;
    if let Some(snap) = group.strip_prefix("snap.") {
        // snap.firefox.firefox-<number>.scope, whose launcher is firefox_firefox.
        let (snap, app) = snap.strip_suffix(".scope")?.split_once('.')?;
        return Some(format!("{snap}_{}", app.split('-').next()?));
    }
    let name = group.strip_prefix("app-")?;
    // A '-' in the name itself is written as \x2d.
    let id = match name.strip_suffix(".scope") {
        Some(name) => name.rsplit_once('-')?.0.rsplit('-').next()?,
        None => name.strip_suffix(".service")?.split('@').next()?.rsplit('-').next()?,
    };
    (!id.is_empty()).then(|| id.replace("\\x2d", "-"))
}

/// Free and total bytes of the disk a folder is on. Free is what this user may still fill.
pub(crate) fn room(folder: &Path) -> Option<(i64, i64)> {
    let path = std::ffi::CString::new(folder.as_os_str().as_bytes()).ok()?;
    let mut answer = std::mem::MaybeUninit::<libc::statvfs>::zeroed();
    // SAFETY: the path ends with a zero and `answer` has the size the call fills; it is read only after success.
    let answer = unsafe {
        if libc::statvfs(path.as_ptr(), answer.as_mut_ptr()) != 0 { return None }
        answer.assume_init()
    };
    #[allow(clippy::unnecessary_cast)]
    let block = answer.f_frsize as i64;
    #[allow(clippy::unnecessary_cast)]
    Some((answer.f_bavail as i64 * block, answer.f_blocks as i64 * block))
}

/// The disks people know: the one Linux starts from, and others that are built in. Not the parts Linux keeps for itself.
pub(crate) fn disks(mounts: &[Mount]) -> Vec<Mount> {
    let mut found: Vec<Mount> = vec![];
    for mount in mounts {
        let is_root = mount.place == Path::new("/");
        let is_disk = mount.source.starts_with("/dev/") && !["/dev/loop", "/dev/zram", "/dev/fuse"].iter().any(|start| mount.source.starts_with(start));
        let is_own = ["/boot", "/efi", "/snap", "/var", "/usr", "/etc", "/run/snapd", "/nix"].iter().any(|place| mount.place.starts_with(place));
        if !is_root && (!is_disk || is_own) { continue }
        // The same disk can be mounted in more places, as btrfs does. The shortest one is the disk itself.
        match found.iter_mut().find(|known| known.source == mount.source) {
            Some(known) => if mount.place.as_os_str().len() < known.place.as_os_str().len() { *known = mount.clone() },
            None => found.push(mount.clone()),
        }
    }
    found.sort_by_key(|mount| (mount.place != Path::new("/"), mount.place.clone()));
    found
}

/// The folder in /sys about a whole disk, given one of its parts: "/dev/nvme0n1p2" is on nvme0n1.
pub(crate) fn block(source: &str) -> Option<PathBuf> {
    let name = std::fs::canonicalize(source).ok()?.file_name()?.to_owned();
    let part = std::fs::canonicalize(Path::new("/sys/class/block").join(name)).ok()?;
    part.ancestors().take(2).find(|folder| folder.join("queue").is_dir()).map(Path::to_path_buf)
}

pub(crate) fn text(path: impl AsRef<Path>) -> Option<String> { std::fs::read_to_string(path).ok().map(|text| text.trim().to_string()).filter(|text| !text.is_empty()) }

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_memory_and_processor() {
        let text = "MemTotal:       16303428 kB\nMemFree:         1000000 kB\nMemAvailable:    8151714 kB\nSwapCached: 5 kB\nSwapTotal:       2097148 kB\nSwapFree:        1048574 kB\n";
        assert_eq!(memory(text), Some(Memory { total: 16_303_428 * 1024, available: 8_151_714 * 1024, swap_total: 2_097_148 * 1024, swap_free: 1_048_574 * 1024 }));
        assert_eq!(memory("MemTotal: 5 kB"), None);
        assert_eq!(processor_time("cpu  100 5 50 800 40 1 4 0 30 0\ncpu0 1 1 1 1\n"), Some((160, 1000)));
        assert_eq!(processor_time("intr 5"), None);
    }

    const MOUNTS: &str = "22 1 259:2 / / rw,relatime shared:1 - ext4 /dev/nvme0n1p2 rw
23 22 259:1 / /boot/efi rw - vfat /dev/nvme0n1p1 rw
24 22 0:5 / /proc rw - proc proc rw
25 22 7:1 / /snap/core/1 ro - squashfs /dev/loop1 ro
26 22 8:1 / /media/dina/My\\040Data rw - ext4 /dev/sda1 rw
27 22 0:60 / /home/dina/phone rw - fuse.sshfs dina@server:/ rw
28 22 259:2 /srv /srv/shared rw - ext4 /dev/nvme0n1p2 rw";

    #[test]
    fn shows_only_real_disks_and_never_deletes_into_another_one() {
        let mounts = read_mounts(MOUNTS);
        assert_eq!(disks(&mounts).iter().map(|mount| mount.place.to_str().unwrap()).collect::<Vec<_>>(), ["/", "/media/dina/My Data"]);
        assert!(holds_mount(Path::new("/home/dina/phone"), &mounts) && holds_mount(Path::new("/home/dina"), &mounts));
        assert!(!holds_mount(Path::new("/home/dina/phones"), &mounts) && !holds_mount(Path::new("/home/dina/work"), &mounts));
    }

    #[test]
    fn finds_ports_and_what_a_program_has_loaded() {
        let text = "  sl  local_address rem_address   st tx_queue rx_queue tr tm->when retrnsmt   uid  timeout inode\n   0: 0100007F:0BB8 00000000:0000 0A 00000000:00000000 00:00000000 00000000  1000        0 41234 1\n   1: 0100007F:1F90 0100007F:9999 01 0:0 0:0 0 1000 0 555 1\n";
        assert_eq!(listening(text), HashMap::from([(41_234, 3000)]));
        let maps = "7f00-7f01 r--p 00000000 103:02 42 /home/dina/my work/data.db\n7f02-7f03 rw-p 00000000 00:00 0 \n7ffe-7fff r-xp 0 0 0 [vdso]\n";
        assert_eq!(loaded(maps).collect::<Vec<_>>(), [PathBuf::from("/home/dina/my work/data.db")]);
    }

    #[test]
    fn tells_which_app_a_process_belongs_to() {
        let app = |group: &str| app_of(&format!("0::/user.slice/user-1000.slice/user@1000.service/app.slice/{group}\n"));
        assert_eq!(app("app-gnome-org.gnome.Nautilus-4321.scope").as_deref(), Some("org.gnome.Nautilus"));
        assert_eq!(app("app-gnome-google\\x2dchrome-4321.scope").as_deref(), Some("google-chrome"));
        assert_eq!(app("app-flatpak-com.spotify.Client-99.scope").as_deref(), Some("com.spotify.Client"));
        assert_eq!(app("app-org.kde.dolphin@5f3a.service").as_deref(), Some("org.kde.dolphin"));
        assert_eq!(app("snap.firefox.firefox-12ab-34.scope").as_deref(), Some("firefox_firefox"));
        for other in ["dbus.service", "vte-spawn-1.scope", "app-.scope", "gnome-terminal-server.service"] { assert_eq!(app(other), None, "{other}") }
    }
}
