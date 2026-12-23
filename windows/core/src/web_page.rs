//! The server and the project path in a remote address, and the links worked out from them.

/// The server and the project path in a remote address, whichever way it is written.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RemoteAddress {
    /// "github.com"
    pub host: String,
    /// "/owner/name.git"
    pub path: String,
    /// Git over SSH rather than over a web address.
    pub uses_ssh: bool,
}

impl RemoteAddress {
    /// Understands "https://host/owner/name.git", "git@host:owner/name.git" and "ssh://git@host/owner/name.git".
    pub fn new(remote: &str) -> Option<RemoteAddress> {
        let rest = if let Some(index) = remote.find("://") {
            remote[index + 3..].to_string()
        } else {
            // "git@host:owner/name.git" is the same address with a slash instead of the colon.
            let index = remote.find(':')?;
            format!("{}/{}", &remote[..index], &remote[index + 1..])
        };
        let slash = rest.find('/')?;
        // A name, password or token in front of the host must not end up in the link.
        let mut host = rest[..slash].rsplit('@').next().unwrap_or("").to_string();
        // People with two accounts often give the second one its own SSH name.
        for real in ["github.com", "gitlab.com"] {
            if host.starts_with(&format!("{real}-")) {
                host = real.to_string();
            }
        }
        if !remote.starts_with("http") {
            host = host.split(':').next().unwrap_or("").to_string();
        }
        Some(RemoteAddress { host, path: rest[slash..].to_string(), uses_ssh: !remote.starts_with("http") })
    }
}

/// Links to a project on GitHub or GitLab, worked out from its remote address.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct WebPage {
    project: String,
    is_gitlab: bool,
}

impl WebPage {
    pub fn new(remote: &str) -> Option<WebPage> {
        let address = RemoteAddress::new(remote)?;
        let is_gitlab = address.host.contains("gitlab");
        if !address.host.contains('.') || !(address.host.contains("github") || is_gitlab) {
            return None;
        }
        let mut path = address.path;
        if path.ends_with('/') {
            path.pop();
        }
        if path.ends_with(".git") {
            path.truncate(path.len() - 4);
        }
        Some(WebPage { project: format!("https://{}{path}", address.host), is_gitlab })
    }

    pub fn commit(&self, hash: &str) -> String {
        format!("{}{}{hash}", self.project, if self.is_gitlab { "/-/commit/" } else { "/commit/" })
    }

    /// The form for a new pull request, or merge request on GitLab, with the branches filled in.
    pub fn new_request(&self, branch: &str, base: &str) -> String {
        if self.is_gitlab {
            // The brackets of each name belong in the link spelled out.
            return format!(
                "{}/-/merge_requests/new?merge_request%5Bsource_branch%5D={}&merge_request%5Btarget_branch%5D={}",
                self.project,
                encode(branch, QUERY_ALLOWED),
                encode(base, QUERY_ALLOWED)
            );
        }
        format!("{}/compare/{}...{}?expand=1", self.project, encode(base, PATH_ALLOWED), encode(branch, PATH_ALLOWED))
    }
}

/// What a URL path may keep as it is.
const PATH_ALLOWED: &str = "-._~!$&'()*+,;=:@/";
/// What a query value may keep: "&" and "=" would end the item.
const QUERY_ALLOWED: &str = "-._~/";

/// Percent-encoding, byte by byte, so a name such as "fix/a#1" survives the link.
fn encode(text: &str, allowed: &str) -> String {
    let mut out = String::new();
    for byte in text.bytes() {
        let character = byte as char;
        if character.is_ascii_alphanumeric() || allowed.contains(character) {
            out.push(character);
        } else {
            out.push_str(&format!("%{byte:02X}"));
        }
    }
    out
}
