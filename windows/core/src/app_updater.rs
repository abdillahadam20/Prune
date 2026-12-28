//! Finds a newer Prune and hands it to its installer. Goes online only when called, and nothing is installed without a click.

use crate::shell::command;
use serde::{Deserialize, Serialize};
use std::path::{Path, PathBuf};

pub const RELEASE_PAGE: &str = "https://github.com/abdillahadam20/Prune/releases/latest";
const LATEST: &str = "https://api.github.com/repos/abdillahadam20/Prune/releases/latest";
const DOWNLOADS: &str = "https://github.com/abdillahadam20/Prune/releases/download/";
/// The installer's name in every release. The Mac app looks for `Prune.dmg` in the same one.
const INSTALLER: &str = if cfg!(target_os = "linux") { "Prune.deb" } else { "Prune-Setup.exe" };

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AppUpdate {
    pub version: String,
    download: String,
    /// GitHub's own fingerprint of the file, in hex.
    sha256: String,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Problem {
    Offline,
    NoAnswer,
    /// The file is not what the release says it is.
    Damaged,
    /// Windows did not start the installer.
    NotPermitted,
}

/// The curl that Windows brings along, with the user's own settings for it left out.
fn curl(seconds: &str) -> std::process::Command {
    let mut curl = match std::env::var("SystemRoot") {
        Ok(root) if cfg!(windows) => command(&format!(r"{root}\System32\curl.exe")),
        _ => command("curl"),
    };
    curl.args(["-q", "-s", "-L", "-m", seconds, "--proto", "=https", "--proto-redir", "=https", "-A", "Prune"]);
    curl
}

/// None when this version is the newest.
pub fn check(current: &str) -> Result<Option<AppUpdate>, Problem> {
    let output = curl("20").args(["-H", "Accept: application/vnd.github+json", "-w", "\n%{http_code}", LATEST]).output().map_err(|_| Problem::Offline)?;
    if !output.status.success() {
        return Err(Problem::Offline);
    }
    let answer = String::from_utf8_lossy(&output.stdout);
    match answer.rsplit_once('\n') {
        Some((body, "200")) => read(body, current),
        _ => Err(Problem::NoAnswer),
    }
}

/// A release can be out for the Mac before the Windows installer is in it, and then there is nothing new here yet.
fn read(answer: &str, current: &str) -> Result<Option<AppUpdate>, Problem> {
    #[derive(Deserialize)]
    struct Asset { name: String, digest: Option<String>, browser_download_url: String }
    #[derive(Deserialize)]
    struct Release { tag_name: String, assets: Vec<Asset> }

    let release: Release = serde_json::from_str(answer).map_err(|_| Problem::NoAnswer)?;
    let version = release.tag_name.strip_prefix('v').unwrap_or(&release.tag_name);
    let newest = numbers(version).ok_or(Problem::NoAnswer)?;
    if Some(newest) <= numbers(current) {
        return Ok(None);
    }
    let Some(file) = release.assets.into_iter().find(|asset| asset.name == INSTALLER) else { return Ok(None) };
    let digest = file.digest.as_deref().and_then(|digest| digest.strip_prefix("sha256:")).ok_or(Problem::NoAnswer)?;
    if !file.browser_download_url.starts_with(DOWNLOADS) {
        return Err(Problem::NoAnswer);
    }
    Ok(Some(AppUpdate { version: version.into(), download: file.browser_download_url, sha256: digest.to_lowercase() }))
}

/// "0.10.2" as [0, 10, 2], so that 0.10 comes after 0.9.
fn numbers(version: &str) -> Option<Vec<u32>> { version.split('.').map(|part| part.parse().ok()).collect() }

/// Downloads the installer into a new folder of its own and checks it. Nothing is started yet.
pub fn download(update: &AppUpdate) -> Result<PathBuf, Problem> {
    // Installing a package takes a password, so on Linux the user does that from the release page.
    if cfg!(target_os = "linux") { return Err(Problem::NotPermitted) }
    let stamp = std::time::UNIX_EPOCH.elapsed().map_or(0, |passed| passed.as_nanos());
    let folder = std::env::temp_dir().join(format!("prune-update-{stamp}"));
    std::fs::create_dir(&folder).map_err(|_| Problem::NotPermitted)?;
    let file = folder.join(INSTALLER);
    let result = fetch(update, &file);
    if result.is_err() {
        let _ = std::fs::remove_dir_all(&folder);
    }
    result.map(|()| file)
}

fn fetch(update: &AppUpdate, file: &Path) -> Result<(), Problem> {
    let output = curl("900").arg("-w").arg("%{http_code}").arg("-o").arg(file).arg(&update.download).output().map_err(|_| Problem::Offline)?;
    if !output.status.success() {
        return Err(Problem::Offline);
    }
    if output.stdout != b"200" {
        return Err(Problem::NoAnswer);
    }
    verify(file, &update.sha256)
}

fn verify(file: &Path, sha256: &str) -> Result<(), Problem> {
    if fingerprint(file).is_some_and(|found| found == sha256) { Ok(()) } else { Err(Problem::Damaged) }
}

#[cfg(windows)]
fn fingerprint(file: &Path) -> Option<String> {
    use windows::Win32::Security::Cryptography::{BCryptHash, BCRYPT_SHA256_ALG_HANDLE};
    let data = std::fs::read(file).ok()?;
    let mut hash = [0u8; 32];
    // SAFETY: both buffers live through the call, and the handle is one Windows keeps for everyone.
    unsafe { BCryptHash(BCRYPT_SHA256_ALG_HANDLE, None, &data, &mut hash) }.ok().ok()?;
    Some(hash.iter().map(|byte| format!("{byte:02x}")).collect())
}

/// Only for the tests on a Mac.
#[cfg(not(windows))]
fn fingerprint(file: &Path) -> Option<String> {
    let output = command("shasum").args(["-a", "256"]).arg(file).output().ok()?;
    String::from_utf8_lossy(&output.stdout).split(' ').next().map(String::from)
}

/// Starts the checked installer. It shows its progress, waits for no answers and opens Prune again; the caller closes Prune.
pub fn start(installer: &Path, update: &AppUpdate) -> Result<(), Problem> {
    // Some time may have passed since the download.
    verify(installer, &update.sha256)?;
    command(&installer.to_string_lossy()).args(["/P", "/UPDATE", "/R"]).spawn().map(|_| ()).map_err(|_| Problem::NotPermitted)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn answer(tag: &str, name: &str, digest: &str, address: &str) -> String {
        format!(r#"{{"tag_name":"{tag}","assets":[{{"name":"Prune.dmg","digest":null,"browser_download_url":"https://github.com/x"}},{{"name":"{name}","digest":{digest},"browser_download_url":"{address}"}}]}}"#)
    }

    #[test]
    fn finds_only_a_newer_release_with_an_installer() {
        let address = format!("{DOWNLOADS}v0.10.0/{INSTALLER}");
        let new = answer("v0.10.0", INSTALLER, r#""sha256:AB12""#, &address);
        let update = read(&new, "0.9.3").unwrap().unwrap();
        assert_eq!((update.version.as_str(), update.sha256.as_str(), update.download.as_str()), ("0.10.0", "ab12", address.as_str()));
        assert_eq!(read(&new, "0.10.0"), Ok(None));
        assert_eq!(read(&new, "0.11.0"), Ok(None));
        // Out for the Mac only.
        assert_eq!(read(&answer("v0.10.0", "Other.zip", "null", &address), "0.9.3"), Ok(None));
    }

    #[test]
    fn refuses_what_it_cannot_trust() {
        let address = format!("{DOWNLOADS}v0.2.0/{INSTALLER}");
        assert_eq!(read(&answer("v0.2.0", INSTALLER, "null", &address), "0.1.0"), Err(Problem::NoAnswer));
        assert_eq!(read(&answer("v0.2.0", INSTALLER, r#""sha256:ab""#, "https://example.com/Prune-Setup.exe"), "0.1.0"), Err(Problem::NoAnswer));
        assert_eq!(read(&answer("latest", INSTALLER, r#""sha256:ab""#, &address), "0.1.0"), Err(Problem::NoAnswer));
        assert_eq!(read("<html>", "0.1.0"), Err(Problem::NoAnswer));
    }

    #[test]
    fn a_changed_file_is_never_started() {
        let file = std::env::temp_dir().join(format!("prune-fingerprint-{}", std::process::id()));
        std::fs::write(&file, "abc").unwrap();
        let right = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
        assert_eq!(verify(&file, right), Ok(()));
        let update = AppUpdate { version: "1".into(), download: String::new(), sha256: right.into() };
        std::fs::write(&file, "abd").unwrap();
        assert_eq!(start(&file, &update), Err(Problem::Damaged));
        std::fs::remove_file(&file).unwrap();
    }
}
