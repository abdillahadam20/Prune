//! Pages that open in the user's own browser. No address ever comes from the window.

use crate::git::background;
use prune_core::shell::command;

/// Hands the address straight to the browser, without a shell that would read it.
pub fn open(page: &str) -> Result<(), String> {
    let mut browser = if cfg!(windows) { command("rundll32") } else { command("open") };
    if cfg!(windows) { browser.arg("url.dll,FileProtocolHandler"); }
    browser.arg(page).spawn().map(|_| ()).map_err(|error| error.to_string())
}

/// Prune itself sends nothing. The version is in the address so nobody has to look it up.
#[tauri::command]
pub async fn open_feedback(is_indonesian: bool) -> Result<(), String> {
    background(move || open(&feedback_page(is_indonesian))).await?
}

fn feedback_page(is_indonesian: bool) -> String {
    let language = if is_indonesian { "/id" } else { "" };
    format!("https://getprune.web.id{language}/feedback?system=Windows&version={}", env!("CARGO_PKG_VERSION"))
}

#[cfg(test)]
mod tests {
    #[test]
    fn the_feedback_page_follows_the_language() {
        assert!(super::feedback_page(true).starts_with("https://getprune.web.id/id/feedback?system=Windows&version="));
        assert!(super::feedback_page(false).starts_with("https://getprune.web.id/feedback?"));
    }
}
