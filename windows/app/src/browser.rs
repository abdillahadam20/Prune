//! Pages that open in the user's own browser, and feedback. No address ever comes from the window.

use crate::git::background;
use prune_core::feedback::{self, Note, Sent};
use prune_core::shell::{command, start};

/// Hands the address straight to the browser, without a shell that would read it.
pub fn open(page: &str) -> Result<(), String> {
    let mut browser = command(if cfg!(windows) { "rundll32" } else if cfg!(target_os = "linux") { "xdg-open" } else { "open" });
    if cfg!(windows) { browser.arg("url.dll,FileProtocolHandler"); }
    start(browser.arg(page))
}

/// What the user wrote and pressed Send for, and nothing else but the version.
#[tauri::command]
pub async fn send_feedback(note: Note) -> Result<Sent, String> {
    background(move || feedback::send(&note, env!("CARGO_PKG_VERSION"))).await
}

/// Where people can give something for Prune.
#[derive(serde::Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum SupportPage { Github, Saweria }

#[tauri::command]
pub async fn open_support(page: SupportPage) -> Result<(), String> {
    background(move || open(match page {
        SupportPage::Github => "https://github.com/sponsors/abdillahadam20",
        SupportPage::Saweria => "https://saweria.co/adamabdillah20",
    })).await?
}

/// For when sending from the app fails. The version is in the address so nobody has to look it up.
#[tauri::command]
pub async fn open_feedback(is_indonesian: bool) -> Result<(), String> {
    background(move || open(&feedback_page(is_indonesian))).await?
}

fn feedback_page(is_indonesian: bool) -> String {
    let language = if is_indonesian { "/id" } else { "" };
    format!("https://getprune.web.id{language}/feedback?system={}&version={}", feedback::SYSTEM, env!("CARGO_PKG_VERSION"))
}

#[cfg(test)]
mod tests {
    #[test]
    fn the_feedback_page_follows_the_language() {
        assert!(super::feedback_page(true).starts_with("https://getprune.web.id/id/feedback?system=Windows&version="));
        assert!(super::feedback_page(false).starts_with("https://getprune.web.id/feedback?"));
    }
}
