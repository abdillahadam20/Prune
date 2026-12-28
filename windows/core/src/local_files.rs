//! Says what an ignored file is. It only explains: nothing is ticked or deleted because of it.

use serde::Serialize;
use std::path::Path;

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum LocalKind {
    /// A build or a start of the project makes it again.
    Rebuilt,
    /// Such as .env, which often holds passwords.
    Settings,
    Key,
    Database,
    /// Settings of an editor or an AI tool.
    Tool,
    Unknown,
}

/// Something git ignores that exists only in one task's folder, and what it most likely is.
#[derive(Clone, Debug, PartialEq, Serialize)]
pub struct LocalFile {
    pub path: String,
    pub kind: LocalKind,
}

const REBUILT: &[&str] = &[
    ".output", ".angular", ".astro", ".docusaurus", ".dart_tool", ".nyc_output", "storybook-static", "playwright-report", "test-results",
];
const TOOLS: &[&str] = &[".vscode", ".idea", ".zed", ".cursor", ".claude"];
const KEY_ENDINGS: &[&str] = &["pem", "key", "p8", "p12", "pfx", "jks", "keystore", "mobileprovision"];
const KEY_NAMES: &[&str] = &["id_rsa", "id_ed25519", "id_ecdsa", "credentials.json"];

/// `path` as git lists it, with a slash at the end of a folder.
pub fn kind(path: &str, folder: &Path) -> LocalKind {
    let lower = path.to_lowercase();
    let parts: Vec<&str> = lower.split('/').filter(|part| !part.is_empty()).collect();
    let Some((&name, parents)) = parts.split_last() else { return LocalKind::Unknown };
    let place = folder.join(path);
    if path.ends_with('/') {
        if REBUILT.contains(&name) || is_nuxt_content(&place, name) || is_tauri_schemas(&place, name) {
            return LocalKind::Rebuilt;
        }
        // Claude Code can keep whole worktrees in its folder.
        let is_tool = TOOLS.contains(&name) && names(&place).is_some_and(|names| !names.iter().any(|name| name == "worktrees"));
        return if is_tool { LocalKind::Tool } else { LocalKind::Unknown };
    }
    let ending = name.rsplit('.').next().unwrap_or_default();
    if name.starts_with(".env") || name.starts_with(".dev.vars") || ending == "env" {
        LocalKind::Settings
    } else if KEY_NAMES.contains(&name) || KEY_ENDINGS.contains(&ending) {
        LocalKind::Key
    } else if ending.starts_with("sqlite") || ending == "db" {
        LocalKind::Database
    } else if parents.iter().any(|part| TOOLS.contains(part)) {
        LocalKind::Tool
    } else {
        LocalKind::Unknown
    }
}

/// Nuxt Content's copy of the pages. Anything else in .data can be a database someone filled.
fn is_nuxt_content(place: &Path, name: &str) -> bool {
    name == ".data" && names(place).is_some_and(|names| names == ["content"])
        && names(&place.join("content")).is_some_and(|files| !files.is_empty() && files.iter().all(|file| file.starts_with("contents.sqlite")))
}

/// Tauri writes schemas on every build. Its Android and Apple projects sit there too, and people edit those.
fn is_tauri_schemas(place: &Path, name: &str) -> bool {
    name == "gen" && names(place).is_some_and(|names| names == ["schemas"])
        && place.parent().is_some_and(|parent| parent.join("tauri.conf.json").exists())
}

fn names(place: &Path) -> Option<Vec<String>> {
    let entries = std::fs::read_dir(place).ok()?.collect::<Result<Vec<_>, _>>().ok()?;
    Some(entries.iter().map(|entry| entry.file_name().to_string_lossy().into_owned())
        .filter(|name| !["Thumbs.db", "desktop.ini", ".DS_Store"].contains(&name.as_str())).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn says_what_a_local_file_is() {
        let root = std::env::temp_dir().join(format!("prune-local-{}", std::process::id()));
        let write = |path: &str| {
            let path = root.join(path);
            std::fs::create_dir_all(path.parent().unwrap()).unwrap();
            std::fs::write(path, "x").unwrap();
        };
        for path in ["site/.output/a", "site/.data/content/contents.sqlite", "app/gen/schemas/a.json", "app/tauri.conf.json",
                     "api/.data/content/contents.sqlite", "api/.data/shop.sqlite", "phone/gen/schemas/a", "phone/gen/android/a", "phone/tauri.conf.json",
                     "other/gen/schemas/a", ".vscode/a", ".claude/worktrees/a/b", "notes/a"] {
            write(path);
        }
        let found = |path: &str| kind(path, &root);
        for path in ["site/.output/", "site/.data/", "app/gen/"] { assert_eq!(found(path), LocalKind::Rebuilt, "{path}") }
        for path in [".env", "api/.env.local", "prod.env", ".dev.vars"] { assert_eq!(found(path), LocalKind::Settings, "{path}") }
        for path in ["certs/site.pem", "id_rsa"] { assert_eq!(found(path), LocalKind::Key, "{path}") }
        for path in ["dev.db", "data/shop.sqlite3", "shop.sqlite-wal"] { assert_eq!(found(path), LocalKind::Database, "{path}") }
        for path in [".vscode/", ".claude/settings.local.json"] { assert_eq!(found(path), LocalKind::Tool, "{path}") }
        for path in ["api/.data/", "phone/gen/", "other/gen/", ".claude/", "notes/", "todo.txt", ".output"] {
            assert_eq!(found(path), LocalKind::Unknown, "{path}");
        }
        std::fs::remove_dir_all(&root).unwrap();
    }
}
