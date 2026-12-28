//! Hands one note to the Google Form behind getprune.web.id/feedback. Goes online only when called, after a click on Send.

use crate::shell::command;
use serde::{Deserialize, Serialize};
use std::io::Write;
use std::process::Stdio;

const FORM: &str = "https://docs.google.com/forms/d/e/1FAIpQLSeiCjphQ3PvhQBpupQNojXpanr-UsBQFsMjjErON3kW-cLNGA/formResponse";

/// As the form and the website know it.
pub const SYSTEM: &str = if cfg!(target_os = "linux") { "Linux" } else { "Windows" };

#[derive(Clone, Copy, Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum Kind { Broken, Idea, Other }

impl Kind {
    /// The answers as the form knows them. They must match the form word for word.
    fn answer(self) -> &'static str {
        match self {
            Kind::Broken => "Something is broken / Ada yang rusak",
            Kind::Idea => "An idea / Ide atau saran",
            Kind::Other => "Something else / Lainnya",
        }
    }
}

#[derive(Debug, Deserialize)]
pub struct Note {
    pub kind: Kind,
    pub text: String,
    pub email: String,
    /// One to five, or None when the user gave none.
    pub stars: Option<u8>,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Sent { Sent, Offline, Refused }

/// Through the curl that Windows brings along, so Prune needs no network code of its own.
pub fn send(note: &Note, version: &str) -> Sent {
    let program = match std::env::var("SystemRoot") {
        Ok(root) if cfg!(windows) => format!(r"{root}\System32\curl.exe"),
        _ => "curl".into(),
    };
    let nowhere = if cfg!(windows) { "NUL" } else { "/dev/null" };
    let child = command(&program)
        // -q comes first: settings the user made for curl do not apply here.
        .args(["-q", "-s", "-m", "20", "--proto", "=https", "-o", nowhere, "-w", "%{http_code} %{url_effective}", "--data-binary", "@-", FORM])
        .stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::null())
        .spawn();
    let Ok(mut child) = child else { return Sent::Offline };
    // The note goes in through the pipe, so it never shows in the list of running programs.
    let is_written = child.stdin.take().is_some_and(|mut pipe| pipe.write_all(body(note, version).as_bytes()).is_ok());
    match child.wait_with_output() {
        Ok(output) if is_written && output.status.success() => read(&String::from_utf8_lossy(&output.stdout)),
        _ => Sent::Offline,
    }
}

/// A form that is closed sends the browser to another page.
fn read(answer: &str) -> Sent { if answer.trim() == format!("200 {FORM}") { Sent::Sent } else { Sent::Refused } }

fn body(note: &Note, version: &str) -> String {
    let stars = note.stars.filter(|stars| (1..=5).contains(stars)).map(|stars| stars.to_string()).unwrap_or_default();
    // The form has no answer for Linux and refuses words it does not know, so there the note says it.
    let (text, system) = if cfg!(target_os = "linux") { (format!("{}\n\n{SYSTEM}", note.text.trim()), "") } else { (note.text.trim().to_string(), SYSTEM) };
    [("1925272755", note.kind.answer()), ("1291145846", &text), ("1269211061", system), ("1534132355", version), ("9136434", note.email.trim()), ("595691737", &stars)]
        .iter()
        .filter(|(_, value)| !value.is_empty())
        .map(|(question, value)| format!("entry.{question}={}", encoded(value)))
        .collect::<Vec<_>>()
        .join("&")
}

fn encoded(text: &str) -> String {
    text.bytes().map(|byte| match byte {
        b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'.' | b'_' | b'~' => char::from(byte).to_string(),
        _ => format!("%{byte:02X}"),
    }).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writes_the_note_as_the_form_expects_it() {
        let mut note = Note { kind: Kind::Idea, text: "  a+b & c=d\né ".into(), email: String::new(), stars: None };
        let system = if cfg!(target_os = "linux") { "%0A%0ALinux" } else { "&entry.1269211061=Windows" };
        assert_eq!(body(&note, "0.1.1"), format!("entry.1925272755=An%20idea%20%2F%20Ide%20atau%20saran&entry.1291145846=a%2Bb%20%26%20c%3Dd%0A%C3%A9{system}&entry.1534132355=0.1.1"));
        note.email = "dina@example.com".into();
        note.stars = Some(4);
        assert!(body(&note, "0.1.1").ends_with("&entry.9136434=dina%40example.com&entry.595691737=4"));
        // The form knows five stars at most.
        note.stars = Some(9);
        assert!(!body(&note, "0.1.1").contains("595691737"));
    }

    #[test]
    fn only_the_forms_own_yes_counts() {
        assert_eq!(read(&format!("200 {FORM}")), Sent::Sent);
        assert_eq!(read(&format!("400 {FORM}")), Sent::Refused);
        assert_eq!(read(&format!("302 {FORM}")), Sent::Refused);
    }
}
