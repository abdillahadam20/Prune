import Foundation

/// One project folder as it is right now: what changed, and how far it is from the server.
public struct WorkingCopy: Equatable, Sendable {
    public var folder: URL
    /// Nil when the folder is not on any branch.
    public var branch: String?
    /// Empty before the first commit.
    public var head: String
    public var files: [WorkDetails.ChangedFile]
    /// A merge, rebase or the like that was started and not finished.
    public var isUnfinished: Bool
    /// "Name <email>", the way the next commit will be signed. Nil when git does not know.
    public var author: String?
    /// Where pushes go. Nil for a project that exists only on this Mac.
    public var remote: String?
    /// The branch exists on the server, as far as this Mac knows.
    public var isPublished: Bool
    /// Commits the server does not have.
    public var ahead: Int
    /// Commits on the server this folder does not have, as of the last time it was asked.
    public var behind: Int
    /// The branch finished work goes into.
    public var mainBranch: String?
    /// Where a pull request for this branch is opened in the browser.
    public var requestPage: URL?
}

extension WorkDetails.ChangedFile {
    /// Such files start unticked, because a pushed password cannot be taken back.
    public var mayHoldSecrets: Bool {
        let name = (path as NSString).lastPathComponent.lowercased()
        if [".example", ".sample", ".template", ".pub"].contains(where: name.hasSuffix) { return false }
        return name == ".env" || name.hasPrefix(".env.") || name.hasPrefix("id_rsa") || name.hasPrefix("id_ed25519")
            || [".pem", ".key", ".p12", ".pfx", ".keystore", ".jks"].contains(where: name.hasSuffix) || name == "credentials.json"
    }
}
