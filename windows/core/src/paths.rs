//! Windows paths differ in case and in slashes without being different.

use std::path::Path;

/// For comparing only, never for opening: git writes `C:/Work`, Windows `C:\work`.
pub fn key(path: &Path) -> String {
    // Elsewhere '\' is a letter like any other, and a name may hold one.
    let text = if cfg!(target_os = "linux") { path.to_string_lossy().into_owned() } else { path.to_string_lossy().replace('\\', "/") };
    let text = text.strip_prefix("//?/").unwrap_or(&text).trim_end_matches('/').to_string();
    if cfg!(windows) { text.to_lowercase() } else { text }
}

/// True for the folder itself and everything in it.
pub fn is_inside(path: &Path, folder: &Path) -> bool {
    let (path, folder) = (key(path), key(folder));
    path == folder || path.starts_with(&format!("{folder}/"))
}

/// The way a path is written in an address: "/my%20work".
#[cfg(unix)]
pub(crate) fn encoded(path: &Path) -> String {
    use std::os::unix::ffi::OsStrExt;
    path.as_os_str().as_bytes().iter().map(|byte| match byte {
        b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'/' | b'-' | b'.' | b'_' | b'~' => char::from(*byte).to_string(),
        _ => format!("%{byte:02X}"),
    }).collect()
}
#[cfg(unix)]
pub fn address(path: &Path) -> String { format!("file://{}", encoded(path)) }

/// Symlinks, junctions and anything else that leads somewhere else. Prune never goes through one.
pub fn is_link(meta: &std::fs::Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        const DIRECTORY: u32 = 0x10;
        const REPARSE_POINT: u32 = 0x400;
        // Files kept in the cloud are reparse points too, but they lead nowhere.
        let is_reparse = meta.file_attributes() & REPARSE_POINT != 0;
        meta.file_type().is_symlink() || (is_reparse && meta.file_attributes() & DIRECTORY != 0 && !is_cloud(meta))
    }
    #[cfg(not(windows))]
    {
        meta.file_type().is_symlink()
    }
}

/// What Explorer does not show, such as AppData, the page file and desktop.ini. On Linux the name says it, with a dot in front.
pub fn is_hidden(meta: &std::fs::Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        const HIDDEN: u32 = 0x2;
        meta.file_attributes() & HIDDEN != 0
    }
    #[cfg(not(windows))]
    {
        let _ = meta;
        false
    }
}

/// OneDrive and others: listed here, stored elsewhere. Opening one would download it.
pub fn is_cloud(meta: &std::fs::Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        const OFFLINE: u32 = 0x1000;
        const RECALL_ON_OPEN: u32 = 0x4_0000;
        const RECALL_ON_DATA_ACCESS: u32 = 0x40_0000;
        meta.file_attributes() & (OFFLINE | RECALL_ON_OPEN | RECALL_ON_DATA_ACCESS) != 0
    }
    #[cfg(not(windows))]
    {
        let _ = meta;
        false
    }
}

/// The one full name of a folder. Windows also knows it by a short name such as "DINAPU~1", and through links.
pub fn real(path: &Path) -> std::path::PathBuf {
    std::fs::canonicalize(path).unwrap_or_else(|_| path.to_path_buf())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_folder_is_not_inside_one_with_a_similar_name() {
        assert!(is_inside(Path::new("/r/app/x"), Path::new("/r/app")));
        assert!(is_inside(Path::new("/r/app/"), Path::new("/r/app")));
        assert!(!is_inside(Path::new("/r/app-two"), Path::new("/r/app")));
    }

    #[cfg(windows)]
    #[test]
    fn case_and_slashes_do_not_matter() {
        assert!(is_inside(Path::new("C:/Work/App/x"), Path::new(r"c:\work\app")));
        assert!(is_inside(Path::new(r"\\?\C:\Work\x"), Path::new("C:/work")));
    }
}
