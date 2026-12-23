use crate::web_page::RemoteAddress;
use serde::Serialize;

/// What the user still has to do before the server lets git in.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SignIn {
    pub service: Service,
    pub need: Need,
    /// "github.com"
    pub host: String,
    pub uses_ssh: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Service { GitHub, GitLab, Other }

#[derive(Clone, Copy, Debug, PartialEq, Serialize)]
#[serde(rename_all = "camelCase")]
pub enum Need { Account, TrustServer }

impl SignIn {
    /// The words git used for a failure of a push or an update, and the address it was talking to.
    /// None when the words are about something else.
    pub fn needed(words: &str, remote: &str) -> Option<SignIn> {
        const ACCOUNT: &[&str] = &["could not read Username", "could not read Password", "Authentication failed for", "Permission denied (publickey"];
        let need = if words.contains("Host key verification failed") { Need::TrustServer }
            else if ACCOUNT.iter().any(|sign| words.contains(sign)) { Need::Account }
            else { return None };
        // Without a host there is nothing to tell the user to connect to.
        let address = RemoteAddress::new(remote).filter(|address| !address.host.is_empty())?;
        let service = if address.host.contains("github") { Service::GitHub }
            else if address.host.contains("gitlab") { Service::GitLab }
            else { Service::Other };
        Some(SignIn { service, need, host: address.host, uses_ssh: address.uses_ssh })
    }
}
