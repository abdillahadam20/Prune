//! A project's branches, read from the copy on this PC, and what the user typed turned into a
//! name git accepts. Never goes online.

use crate::shell::git;
use serde::Serialize;
use std::collections::BTreeMap;
use std::path::Path;

/// A branch the user can switch to.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Branch {
    /// "fix/total", never with "origin/" in front.
    pub name: String,
    /// Set when it exists only on the server, e.g. "origin".
    pub remote: Option<String>,
    /// The worktree that has it checked out, because git refuses a second one.
    pub folder: Option<String>,
    /// Its last commit, so the newest work comes first. Seconds since 1970.
    pub date: i64,
}

/// Newest first. None when git cannot read the project.
pub fn branches(folder: &Path) -> Option<Vec<Branch>> {
    // The worktree path is where a branch is open, which git will not let a second one use.
    let format = "--format=%(refname)%1f%(worktreepath)%1f%(committerdate:unix)%1f%(symref)";
    let list = ["for-each-ref", "--sort=-committerdate", format, "refs/heads", "refs/remotes"];
    let refs = git(&list, folder)?;
    let remotes = git(&["remote"], folder)?;
    Some(parse(&refs, &remotes.lines().map(String::from).collect::<Vec<_>>()))
}

pub fn parse(refs: &str, remotes: &[String]) -> Vec<Branch> {
    let mut locals: BTreeMap<String, Branch> = BTreeMap::new();
    let mut on_server: BTreeMap<String, Branch> = BTreeMap::new();
    for line in refs.lines() {
        let parts: Vec<&str> = line.splitn(4, '\u{1f}').collect();
        // A symref is another name for a branch, such as origin/HEAD, and not one of its own.
        if parts.len() != 4 || !parts[3].is_empty() {
            continue;
        }
        let Ok(date) = parts[2].parse() else { continue };
        let (refname, worktree) = (parts[0], (!parts[1].is_empty()).then(|| parts[1].to_string()));
        if let Some(name) = refname.strip_prefix("refs/heads/") {
            locals.insert(name.to_string(), Branch { name: name.to_string(), remote: None, folder: worktree, date });
        } else if let Some(rest) = refname.strip_prefix("refs/remotes/") {
            // A remote name may hold a slash too, so match a known one whole instead of cutting at the first.
            let Some(remote) = remotes.iter().filter(|remote| rest.starts_with(&format!("{remote}/"))).max_by_key(|remote| remote.len())
            else {
                continue;
            };
            let Some(name) = rest.strip_prefix(&format!("{remote}/")) else { continue };
            // Several remotes may have it; origin is the one the user's git app shows.
            if let Some(seen) = on_server.get(name) {
                if seen.remote.as_deref() == Some("origin") || remote.as_str() != "origin" {
                    continue;
                }
            }
            on_server.insert(name.to_string(), Branch { name: name.to_string(), remote: Some(remote.clone()), folder: worktree, date });
        }
    }
    // Switching to the local twin is the better offer: it is the one that gets pushed.
    let mut all: Vec<Branch> = locals.into_values().collect();
    let server: Vec<Branch> = on_server.into_values().filter(|branch| !all.iter().any(|local| local.name == branch.name)).collect();
    all.extend(server);
    // Branches that share a commit would otherwise swap places between reads.
    all.sort_by(|a, b| b.date.cmp(&a.date).then_with(|| a.name.cmp(&b.name)));
    all
}

/// What the user typed, as a name git accepts: "Fix the total" becomes "fix-the-total". Empty when nothing usable is left.
pub fn name(from: &str) -> String {
    let mut spaced = String::new();
    for character in from.trim().to_lowercase().chars() {
        if character.is_whitespace() {
            if !spaced.ends_with('-') {
                spaced.push('-');
            }
        } else {
            spaced.push(character);
        }
    }
    let allowed: String = spaced.chars().filter(|character| character.is_alphanumeric() || "-_./".contains(*character)).collect();
    // A run of the same mark reads as a typo, and git refuses some of them outright.
    let folded = collapse(&collapse(&collapse(&allowed, '-'), '/'), '.');
    folded.trim_matches(['-', '.', '/']).to_string()
}

fn collapse(text: &str, mark: char) -> String {
    let mut out = String::with_capacity(text.len());
    let mut seen = false;
    for character in text.chars() {
        if character == mark {
            if seen {
                continue;
            }
            seen = true;
        } else {
            seen = false;
        }
        out.push(character);
    }
    out
}
