import Foundation

/// A branch the user can switch to.
public struct Branch: Equatable, Sendable, Identifiable {
    /// "fix/total", never with "origin/" in front.
    public var name: String
    /// Set when it exists only on the server, e.g. "origin".
    public var remote: String?
    /// The worktree that has it checked out, because git refuses a second one.
    public var folder: String?
    /// Its last commit, so the newest work comes first.
    public var date: Date
    public var id: String { name }
}
