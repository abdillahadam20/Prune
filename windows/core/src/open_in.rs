//! Git apps and editors that can take over from Prune, as far as they are installed.

use crate::shell::command;
use serde::Serialize;
use std::path::{Path, PathBuf};
use std::process::Command;

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
pub struct Tool {
    pub id: &'static str,
    pub name: &'static str,
    /// Where its program may be, relative to one of `Homes`.
    #[serde(skip)]
    places: &'static [(Home, &'static str)],
    /// What comes before the folder.
    #[serde(skip)]
    words: &'static [&'static str],
    /// The folder is glued to this instead of being a word of its own.
    #[serde(skip)]
    prefix: &'static str,
}

#[derive(Clone, Copy, Debug, PartialEq)]
enum Home { Local, Programs, /** The name of a command, on Linux. */ Command }

const fn tool(id: &'static str, name: &'static str, places: &'static [(Home, &'static str)]) -> Tool { Tool { id, name, places, words: &[], prefix: "" } }

const ALL: &[Tool] = &[
    Tool { words: &["-p"], ..tool("gitkraken", "GitKraken", &[(Home::Local, "gitkraken/gitkraken.exe"), (Home::Command, "gitkraken")]) },
    tool("fork", "Fork", &[(Home::Local, "Fork/current/Fork.exe"), (Home::Local, "Fork/Fork.exe")]),
    Tool { words: &["-f"], ..tool("sourcetree", "Sourcetree", &[(Home::Local, "SourceTree/SourceTree.exe"), (Home::Programs, "Atlassian/Sourcetree/SourceTree.exe")]) },
    tool("sublime-merge", "Sublime Merge", &[(Home::Programs, "Sublime Merge/sublime_merge.exe"), (Home::Command, "smerge")]),
    Tool { prefix: "--cli-open=", ..tool("github-desktop", "GitHub Desktop", &[(Home::Local, "GitHubDesktop/GitHubDesktop.exe"), (Home::Command, "github-desktop")]) },
    tool("vscode", "VS Code", &[(Home::Local, "Programs/Microsoft VS Code/Code.exe"), (Home::Programs, "Microsoft VS Code/Code.exe"), (Home::Command, "code")]),
    tool("cursor", "Cursor", &[(Home::Local, "Programs/cursor/Cursor.exe"), (Home::Programs, "cursor/Cursor.exe"), (Home::Command, "cursor")]),
    tool("zed", "Zed", &[(Home::Local, "Programs/Zed/Zed.exe"), (Home::Programs, "Zed/Zed.exe"), (Home::Command, "zed"), (Home::Command, "zeditor")]),
];

/// AppData\Local, and Program Files.
pub struct Homes { pub local: Option<PathBuf>, pub programs: Option<PathBuf>, pub has_commands: bool }

impl Homes {
    pub fn of_this_user() -> Homes {
        let folder = |name| std::env::var_os(name).map(PathBuf::from);
        Homes { local: folder("LOCALAPPDATA"), programs: folder("ProgramFiles"), has_commands: cfg!(target_os = "linux") }
    }
}

impl Tool {
    fn program(&self, homes: &Homes) -> Option<PathBuf> {
        self.places.iter().find_map(|(home, place)| {
            let home = match home {
                Home::Local => homes.local.as_ref(),
                Home::Programs => homes.programs.as_ref(),
                #[cfg(target_os = "linux")]
                Home::Command => return if homes.has_commands { crate::desktop::in_path(place) } else { None },
                #[cfg(not(target_os = "linux"))]
                Home::Command => return None,
            }?;
            // One by one, because Windows wants '\' between the parts.
            let path = place.split('/').fold(home.clone(), |path, part| path.join(part));
            path.is_file().then_some(path)
        })
    }
}

pub fn installed(homes: &Homes) -> Vec<Tool> { ALL.iter().filter(|tool| tool.program(homes).is_some()).copied().collect() }

/// None when it is not one of the known tools, or not installed any more.
pub fn open(id: &str, folder: &Path, homes: &Homes) -> Option<Command> {
    let tool = ALL.iter().find(|tool| tool.id == id)?;
    let folder = folder.to_string_lossy();
    // Git writes C:/Work, which not every program takes.
    let folder = if cfg!(windows) { folder.replace('/', "\\") } else { folder.into_owned() };
    let mut program = command(&tool.program(homes)?.to_string_lossy());
    program.args(tool.words).arg(format!("{}{folder}", tool.prefix));
    Some(program)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn offers_and_opens_only_what_is_installed() {
        let root = std::env::temp_dir().join(format!("prune-open-in-{}", std::process::id()));
        let homes = Homes { local: Some(root.join("Local")), programs: None, has_commands: false };
        for place in ["Local/GitHubDesktop", "Local/Fork"] { std::fs::create_dir_all(root.join(place)).unwrap() }
        std::fs::write(root.join("Local").join("GitHubDesktop").join("GitHubDesktop.exe"), "x").unwrap();
        std::fs::write(root.join("Local").join("Fork").join("Fork.exe"), "x").unwrap();

        let names: Vec<_> = installed(&homes).iter().map(|tool| tool.name).collect();
        assert_eq!(names, ["Fork", "GitHub Desktop"]);
        let words = |id| open(id, Path::new("my work"), &homes).map(|command| command.get_args().map(|word| word.to_string_lossy().into_owned()).collect::<Vec<_>>());
        assert_eq!(words("fork").unwrap(), ["my work"]);
        assert_eq!(words("github-desktop").unwrap(), ["--cli-open=my work"]);
        assert_eq!(words("vscode"), None);
        assert_eq!(words("format-disk"), None);
        std::fs::remove_dir_all(&root).unwrap();
    }
}
