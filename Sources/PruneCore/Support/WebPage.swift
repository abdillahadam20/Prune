import Foundation

/// Links to a project on GitHub or GitLab, worked out from its remote address.
struct WebPage {
    private let project: String
    private let isGitLab: Bool

    /// Understands "https://host/owner/name.git", "git@host:owner/name.git" and "ssh://git@host/owner/name.git".
    init?(remote: String) {
        var rest = remote
        if let scheme = rest.range(of: "://") {
            rest = String(rest[scheme.upperBound...])
        } else if let colon = rest.firstIndex(of: ":") {
            rest.replaceSubrange(colon...colon, with: "/")
        } else {
            return nil
        }
        guard let slash = rest.firstIndex(of: "/") else { return nil }
        // A name, password or token in front of the host must not end up in the link.
        var host = String(rest[..<slash].split(separator: "@").last ?? "")
        // People with two accounts often give the second one its own SSH name.
        for real in ["github.com", "gitlab.com"] where host.hasPrefix(real + "-") { host = real }
        if !remote.hasPrefix("http") { host = String(host.prefix { $0 != ":" }) }
        guard host.contains("."), host.contains("github") || host.contains("gitlab") else { return nil }
        var path = String(rest[slash...])
        if path.hasSuffix("/") { path.removeLast() }
        if path.hasSuffix(".git") { path.removeLast(4) }
        project = "https://" + host + path
        isGitLab = host.contains("gitlab")
    }

    func commit(_ hash: String) -> URL? {
        URL(string: project + (isGitLab ? "/-/commit/" : "/commit/") + hash)
    }

    /// The form for a new pull request, or merge request on GitLab, with the branches filled in.
    func newRequest(from branch: String, into base: String) -> URL? {
        if isGitLab {
            var link = URLComponents(string: project + "/-/merge_requests/new")
            link?.queryItems = [.init(name: "merge_request[source_branch]", value: branch), .init(name: "merge_request[target_branch]", value: base)]
            return link?.url
        }
        guard let from = branch.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let into = base.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
        return URL(string: project + "/compare/\(into)...\(from)?expand=1")
    }
}
