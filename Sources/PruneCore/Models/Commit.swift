import Foundation

/// One line of a project's history.
public struct Commit: Equatable, Sendable, Identifiable {
    public struct Ref: Hashable, Sendable {
        public enum Kind: Sendable { case branch, remote, tag }
        public var name: String
        public var kind: Kind
    }

    public var hash: String
    public var parents: [String]
    public var author: String
    public var date: Date
    public var subject: String
    /// Branches and tags that point here.
    public var refs: [Ref]
    /// How many files it changed. Only read for the commits of one branch.
    public var fileCount: Int?
    public var id: String { hash }
}

/// One commit in full, read when the user clicks it.
public struct CommitDetails: Equatable, Sendable {
    public struct File: Equatable, Sendable {
        public var path: String
        /// Set when the file was renamed.
        public var oldPath: String?
        /// Nil for files that are not text.
        public var added: Int?
        public var removed: Int?
    }

    public var hash: String
    public var author: String
    public var date: Date
    public var subject: String
    /// The message below its first line.
    public var body: String
    public var isMerge: Bool
    /// For a merge: what it brought into the branch.
    public var files: [File]
    /// Its page on GitHub or GitLab. Nil when it was never pushed.
    public var page: URL?
    /// The branches it is on. Only the main one when that has it, because then nearly every branch does.
    public var branches: [String] = []
}

public struct DiffLine: Equatable, Sendable {
    public enum Kind: Sendable { case added, removed, same, gap }
    public var kind: Kind
    public var text: String
}
