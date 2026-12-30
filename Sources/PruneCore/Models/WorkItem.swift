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

/// What else holds the commits of a worktree without a branch of its own.
public enum CommitHolder: Equatable, Sendable {
    case main(String), branch(String)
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
    /// When its folder was made.
    public var createdAt: Date?
    /// Every uncommitted file was in the main branch exactly like this at some time.
    public var hasOnlyMainFiles: Bool
    /// Only for `.detached`. Nil means that its commits may exist only here.
    public var holder: CommitHolder?
    /// Only for the project's own folder, while it is on another branch than the main one: where that branch stands.
    public var ownBranch: WorkState?
    /// Programs that wait on a port and work inside the folder.
    public var servers: [RunningServer] = []
    /// Only when the user turned on GitHub.
    public var pullRequest: PullRequest?

    public init(repo: URL, worktree: Worktree, state: WorkState, uncommittedFiles: Int?, lastCommit: Date?,
                localOnlyFiles: [String]? = [], runningProgram: String? = nil,
                createdAt: Date? = nil, hasOnlyMainFiles: Bool = false) {
        self.repo = repo
        self.worktree = worktree
        self.state = state
        self.uncommittedFiles = uncommittedFiles
        self.lastCommit = lastCommit
        self.localOnlyFiles = localOnlyFiles
        self.runningProgram = runningProgram
        self.createdAt = createdAt
        self.hasOnlyMainFiles = hasOnlyMainFiles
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

    /// Without a branch, but the main version has its commits. Never "done": someone may have just opened it to look at main.
    public var isDetachedInMain: Bool {
        guard state == .detached else { return false }
        if case .main = holder { return true }
        return isDetachedMergedOnGitHub
    }

    /// The pull request is the one of the branch that holds the same commits.
    public var isDetachedMergedOnGitHub: Bool {
        guard state == .detached, let pullRequest else { return false }
        return pullRequest.isInMain && pullRequest.head == worktree.head
    }

    /// The project's own folder, still on a branch that is merged. The name of the main branch it can go back to.
    public var branchToReturnTo: String? {
        guard worktree.isMain else { return nil }
        switch ownBranch {
        case .merged(let base): return base.hasPrefix("origin/") ? String(base.dropFirst("origin/".count)) : base
        case .unmerged:
            guard let pullRequest, pullRequest.isInMain, pullRequest.head == worktree.head else { return nil }
            return pullRequest.base
        default: return nil
        }
    }

    /// The branch whose pull request tells about this work.
    var branchOnGitHub: String? {
        if case .branch(let name) = holder { return name }
        return worktree.branch
    }

    public static let staleAfter: TimeInterval = 30 * 24 * 3600

    public func isStale(now: Date) -> Bool {
        guard let lastCommit else { return false }
        return now.timeIntervalSince(lastCommit) > Self.staleAfter
    }

    public static let emptyAfter: TimeInterval = 3 * 24 * 3600

    /// Made days ago, and still nothing in it that main does not have.
    public func isLeftEmpty(now: Date) -> Bool {
        guard state == .noCommits, uncommittedFiles == 0, let createdAt else { return false }
        return now.timeIntervalSince(createdAt) > Self.emptyAfter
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
            return isStale(now: now) || isLeftEmpty(now: now) || hasOnlyMainFiles || isDetachedInMain ? .needsCheck : .active
        }
    }
}
