import Foundation

public struct Worktree: Equatable, Sendable {
    public var path: String
    public var head: String
    public var branch: String?
    public var isMain: Bool
    /// Git reports the worktree's folder as gone; `git worktree prune` would drop it.
    public var isPrunable: Bool
    /// Someone ran `git worktree lock`; git refuses to remove it.
    public var isLocked: Bool
    public var isDetached: Bool { branch == nil }

    public init(path: String, head: String, branch: String?, isMain: Bool, isPrunable: Bool = false, isLocked: Bool = false) {
        self.path = path
        self.head = head
        self.branch = branch
        self.isMain = isMain
        self.isPrunable = isPrunable
        self.isLocked = isLocked
    }
}
