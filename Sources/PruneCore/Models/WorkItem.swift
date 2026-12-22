import Foundation

/// Where a worktree's branch stands against the repo's main branch.
public enum WorkState: Equatable, Sendable {
    /// The repo's own folder, or a worktree on the main branch.
    case main
    /// Every commit is already in the main branch.
    case merged(into: String)
    /// Branch made, nothing committed yet.
    case noCommits
    /// Has commits the main branch does not. `ahead` is nil when there is no main branch to compare with.
    case unmerged(ahead: Int?)
    case detached
    /// The folder is gone; git still lists it.
    case missing
}

public enum WorkCategory: CaseIterable, Sendable {
    case active, done, needsCheck
}

public struct WorkItem: Equatable, Sendable {
    public var repo: URL
    public var worktree: Worktree
    public var state: WorkState
    /// Nil when git could not tell, which must never read as "nothing to lose".
    public var uncommittedFiles: Int?
    public var lastCommit: Date?

    public init(repo: URL, worktree: Worktree, state: WorkState, uncommittedFiles: Int?, lastCommit: Date?) {
        self.repo = repo
        self.worktree = worktree
        self.state = state
        self.uncommittedFiles = uncommittedFiles
        self.lastCommit = lastCommit
    }

    public static let staleAfter: TimeInterval = 30 * 24 * 3600

    public func isStale(now: Date) -> Bool {
        guard let lastCommit else { return false }
        return now.timeIntervalSince(lastCommit) > Self.staleAfter
    }

    /// The three groups on the Pekerjaan screen. "Done" means safe to remove:
    /// merged with nothing unsaved, or a folder that no longer exists.
    public func category(now: Date = Date()) -> WorkCategory {
        switch state {
        case .missing:
            return .done
        case .main:
            return .active
        case .merged:
            return uncommittedFiles == 0 ? .done : .needsCheck
        case .noCommits, .unmerged, .detached:
            return isStale(now: now) ? .needsCheck : .active
        }
    }
}
