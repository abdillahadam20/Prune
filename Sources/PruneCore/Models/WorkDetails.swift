import Foundation

/// What is going on inside one worktree, read when the user opens it.
public struct WorkDetails: Equatable, Sendable {
    public struct Commit: Equatable, Sendable {
        public var hash: String
        public var date: Date
        public var subject: String
    }

    public struct ChangedFile: Equatable, Sendable {
        public enum Kind: Sendable { case added, changed, deleted }
        public var path: String
        public var kind: Kind
    }

    /// Commits made for this task, newest first.
    public var commits: [Commit]
    /// Not committed yet. Nil when git could not tell.
    public var files: [ChangedFile]?
    /// Ignored by git and only in this folder.
    public var localFiles: [LocalFile] = []
    public var programs: [String]
    public var createdAt: Date?
}
