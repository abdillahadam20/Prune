/// A branch held against the project's main one.
public struct BranchLine: Hashable, Sendable, Identifiable {
    public var branch: Branch
    /// Its newest commit.
    public var tip: String
    /// Commits the main branch does not have. Zero for a branch that was merged, and for a new one.
    public var ahead: Int
    public var isMain: Bool
    public var id: String { branch.name }
}

extension Branch {
    /// Its full name for git.
    var ref: String { remote.map { "refs/remotes/\($0)/\(name)" } ?? "refs/heads/" + name }
}
