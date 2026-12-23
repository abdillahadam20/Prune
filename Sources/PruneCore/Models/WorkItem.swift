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
    /// Files git ignores, such as .env, that exist nowhere else and would be lost. Nil when unknown.
    public var localOnlyFiles: [String]?
    /// A program working inside the folder right now.
    public var runningProgram: String?
    /// Only when the user turned on GitHub.
    public var pullRequest: PullRequest?

    public init(repo: URL, worktree: Worktree, state: WorkState, uncommittedFiles: Int?, lastCommit: Date?,
                localOnlyFiles: [String]? = [], runningProgram: String? = nil) {
        self.repo = repo
        self.worktree = worktree
        self.state = state
        self.uncommittedFiles = uncommittedFiles
        self.lastCommit = lastCommit
        self.localOnlyFiles = localOnlyFiles
        self.runningProgram = runningProgram
    }

    /// Merged on GitHub in a way git cannot see, such as a squash. The last commit here must be the one GitHub merged.
    public var isMergedOnGitHub: Bool {
        guard case .unmerged = state, let pullRequest else { return false }
        return pullRequest.isInMain && pullRequest.head == worktree.head
    }

    /// Everything committed here is in the main branch.
    public var isMerged: Bool {
        if case .merged = state { true } else { isMergedOnGitHub }
    }

    public static let staleAfter: TimeInterval = 30 * 24 * 3600

    public func isStale(now: Date) -> Bool {
        guard let lastCommit else { return false }
        return now.timeIntervalSince(lastCommit) > Self.staleAfter
    }

    /// Whether the user may still remove it by hand when it is not finished. Never pre-ticked, always asked.
    public var canBeRemoved: Bool {
        !worktree.isMain && state != .missing && !worktree.isLocked && runningProgram == nil
    }

    /// The three groups on the Pekerjaan screen. "Done" means safe to remove:
    /// merged with nothing that exists only there, or a folder that no longer exists.
    public func category(now: Date = Date()) -> WorkCategory {
        if runningProgram != nil { return .active }
        if isMerged { return uncommittedFiles == 0 && localOnlyFiles == [] && !worktree.isLocked ? .done : .needsCheck }
        switch state {
        case .missing:
            // The folder may sit on an external disk that is not plugged in.
            return worktree.path.hasPrefix("/Volumes/") || worktree.isLocked ? .needsCheck : .done
        case .main:
            return .active
        case .merged, .noCommits, .unmerged, .detached:
            return isStale(now: now) ? .needsCheck : .active
        }
    }
}
