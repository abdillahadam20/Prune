//! The disk map, measured only in folders made for the test.

mod common;
use common::Sandbox;
use prune_core::disk_map::{self, Kind, Places};
use std::path::Path;

fn places(sandbox: &Sandbox) -> Places {
    Places {
        home: sandbox.0.clone(),
        local: sandbox.path("AppData/Local"),
        roaming: sandbox.path("AppData/Roaming"),
        program_files: sandbox.path("ProgramFiles"),
        program_files_x86: sandbox.path("ProgramFilesX86"),
        program_data: sandbox.path("ProgramData"),
        windows: sandbox.path("Windows"),
    }
}

fn name(path: &Path) -> String { path.file_name().unwrap().to_string_lossy().into_owned() }

fn relative(sandbox: &Sandbox, path: &Path) -> String {
    path.strip_prefix(&sandbox.0).map_or_else(|_| name(path), |rest| rest.to_string_lossy().replace('\\', "/"))
}

fn bytes(sandbox: &Sandbox, folder: &str) -> i64 {
    disk_map::scan(&places(sandbox)).into_iter().find(|entry| relative(sandbox, &entry.path) == folder).map(|entry| entry.bytes()).unwrap()
}

#[test]
fn measures_the_places_windows_fills() {
    let sandbox = Sandbox::new();
    let big = "x".repeat(500_000);
    sandbox.write(".gradle/caches/jars/a", &big);
    sandbox.write("Documents/deep/b", &big[..300_000]);
    sandbox.write("AppData/Local/Temp/c", &big[..150_000]);
    sandbox.write("AppData/Roaming/Code/d", &big[..10_000]);
    sandbox.write("ProgramFiles/App/e", &big[..200_000]);
    sandbox.write("ProgramData/f", &big[..5_000]);
    sandbox.write("Windows/System32/g", &big[..7_000]);

    let map = disk_map::scan(&places(&sandbox));
    let names: Vec<String> = map.iter().map(|entry| relative(&sandbox, &entry.path)).collect();

    // AppData is counted as Local and Roaming, so it is not a row of its own.
    assert!(!names.contains(&"AppData".to_string()));
    assert_eq!(names, [".gradle", "Documents", "ProgramFiles", "AppData/Local", "AppData/Roaming", "ProgramData", "Windows"]);
    assert_eq!(map[0].kind, Kind::Tool);
    assert_eq!(map[1].kind, Kind::Data);
    for entry in &map { assert_eq!(entry.bytes(), entry.parts.iter().map(|part| part.bytes).sum::<i64>()) }

    let gradle = &map[0];
    assert!(gradle.parts[0].name == "caches" && gradle.parts[0].is_folder && gradle.parts[0].is_readable);
    assert!(bytes(&sandbox, ".gradle") > bytes(&sandbox, "Documents"));
    assert!(bytes(&sandbox, "Documents") > bytes(&sandbox, "ProgramFiles"));
    assert!(bytes(&sandbox, "ProgramFiles") > bytes(&sandbox, "AppData/Local"));
    assert!(bytes(&sandbox, "AppData/Local") > bytes(&sandbox, "AppData/Roaming"));
}

#[test]
fn lists_what_is_inside_one_folder() {
    let sandbox = Sandbox::new();
    let big = "x".repeat(400_000);
    sandbox.write("Downloads/big/deep/a", &big);
    // Windows keeps files below 700 bytes in its own list, where they take no space.
    sandbox.write("Downloads/small.txt", &big[..5_000]);

    let found = disk_map::contents(&sandbox.path("Downloads"));
    assert!(found.is_readable);
    assert_eq!(found.parts.iter().map(|part| part.name.as_str()).collect::<Vec<_>>(), ["big", "small.txt"]);
    assert!(found.parts[0].is_folder && found.parts[0].bytes > found.parts[1].bytes);
    assert!(!found.parts[1].is_folder);

    let missing = disk_map::contents(&sandbox.path("does-not-exist"));
    assert!(!missing.is_readable && missing.parts.is_empty());
    let file = disk_map::contents(&sandbox.path("Downloads/small.txt"));
    assert!(!file.is_readable);
}

#[cfg(unix)]
#[test]
fn never_follows_a_link() {
    let sandbox = Sandbox::new();
    let outside = Sandbox::new();
    outside.write("huge/a", &"x".repeat(800_000));
    sandbox.write("Documents/own/b", &"x".repeat(10_000));
    std::os::unix::fs::symlink(&outside.0, sandbox.path("Documents/link")).unwrap();
    std::os::unix::fs::symlink(&outside.0, sandbox.path("Projects")).unwrap();

    let map = disk_map::scan(&places(&sandbox));
    assert!(!map.iter().any(|entry| relative(&sandbox, &entry.path) == "Projects"));
    let documents = map.iter().find(|entry| relative(&sandbox, &entry.path) == "Documents").unwrap();
    assert_eq!(documents.parts.iter().map(|part| part.name.as_str()).collect::<Vec<_>>(), ["own"]);

    let found = disk_map::contents(&sandbox.path("Documents"));
    assert_eq!(found.parts.iter().map(|part| part.name.as_str()).collect::<Vec<_>>(), ["own"]);
    assert!(!disk_map::contents(&sandbox.path("Documents/link")).is_readable);
}

#[cfg(unix)]
#[test]
fn says_so_when_a_folder_cannot_be_read() {
    use std::os::unix::fs::PermissionsExt;
    let sandbox = Sandbox::new();
    sandbox.write("Secret/inner/a", &"x".repeat(100_000));
    let secret = sandbox.path("Secret");
    std::fs::set_permissions(&secret, std::fs::Permissions::from_mode(0o000)).unwrap();

    let found = disk_map::contents(&secret);
    assert!(!found.is_readable && found.parts.is_empty());
    let entry = disk_map::scan(&places(&sandbox)).into_iter().find(|entry| relative(&sandbox, &entry.path) == "Secret").unwrap();
    assert!(!entry.is_readable && entry.parts.is_empty());

    std::fs::set_permissions(&secret, std::fs::Permissions::from_mode(0o755)).unwrap();
}

#[test]
fn shows_every_folder_of_another_disk() {
    let sandbox = Sandbox::new();
    let big = "x".repeat(300_000);
    sandbox.write("Games/Saves/a", &big);
    sandbox.write(".cargo/b", &big[..100_000]);
    sandbox.write("backup.zip", &big[..50_000]);
    sandbox.write("$RECYCLE.BIN/c", &big);
    sandbox.write("System Volume Information/d", &big);

    let map = disk_map::scan_drive(&sandbox.0);
    let found: Vec<(String, Kind)> = map.iter().map(|entry| (relative(&sandbox, &entry.path), entry.kind)).collect();
    assert_eq!(found, [("Games".into(), Kind::Data), (".cargo".into(), Kind::Tool), (String::new(), Kind::Data)]);
    let beside = map.last().unwrap();
    assert!(beside.parts.len() == 1 && beside.parts[0].name == "backup.zip" && !beside.parts[0].is_folder);
}
