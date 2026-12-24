use crate::paths::{is_cloud, is_link};
use std::path::{Path, PathBuf};

/// Folders that hold dependencies, caches, media or app data, never a repo someone works in.
const SKIPPED: &[&str] = &[
    "appdata", "application data", "local settings", "music", "pictures", "videos", "saved games", "$recycle.bin",
    "system volume information", "windows", "program files", "program files (x86)", "programdata",
    "node_modules", "vendor", "pods", "build", "dist", "target", ".next", ".nuxt", ".venv", "venv", "__pycache__", ".vs",
    ".cache", ".npm", ".pnpm-store", ".yarn", ".gradle", ".m2", ".cargo", ".rustup", ".nuget", ".nvm", ".bun", ".deno",
    ".android", ".docker", ".local", ".vscode", ".cursor", ".claude", "library", "applications", "movies", ".trash",
];

/// Git repositories under a folder. Linked worktrees are left out: `git worktree list` on their
/// main repo finds them, wherever they live.
pub fn repos(root: &Path) -> Vec<PathBuf> {
    const DEEPEST: usize = 7;
    let mut found = vec![];
    let mut waiting = vec![(root.to_path_buf(), 0)];
    while let Some((folder, depth)) = waiting.pop() {
        if let Ok(meta) = std::fs::symlink_metadata(folder.join(".git")) {
            // A .git file marks a linked worktree or a submodule: its main repo covers it.
            if meta.is_dir() { found.push(folder) }
            continue;
        }
        if depth == DEEPEST { continue }
        let Ok(children) = std::fs::read_dir(&folder) else { continue };
        for child in children.flatten() {
            let name = child.file_name().to_string_lossy().to_lowercase();
            let is_folder = child.metadata().is_ok_and(|meta| meta.is_dir() && !is_link(&meta) && !is_cloud(&meta));
            if is_folder && !SKIPPED.contains(&name.as_str()) { waiting.push((child.path(), depth + 1)) }
        }
    }
    found.sort();
    found
}
