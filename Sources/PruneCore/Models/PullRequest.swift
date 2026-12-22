import Foundation

/// What GitHub says about a task's branch.
public struct PullRequest: Equatable, Sendable {
    public enum State: Equatable, Sendable { case open, draft, merged, closed }

    public var number: Int
    public var url: URL
    public var state: State
    public var isApproved: Bool
    public var changesRequested: Bool
    public var hasFailedChecks: Bool
    /// The last commit GitHub has for this pull request.
    public var head: String
    /// The branch it goes into.
    public var base: String
    /// Merged, and into the project's main branch rather than another task's.
    public var isInMain = false
}

/// A pull request the user made, in any project on GitHub.
public struct OwnPullRequest: Equatable, Sendable, Identifiable {
    public enum Stage: Equatable, Sendable, CaseIterable { case needsYou, ready, waiting, draft, merged }
    public enum Trouble: Equatable, Sendable { case conflict, failedChecks, changesRequested, checksRunning }

    public var number: Int
    public var title: String
    public var project: String
    public var url: URL
    public var date: Date
    public var stage: Stage
    public var trouble: Trouble?
    public var id: URL { url }
}

public struct PullRequestScan: Sendable {
    public enum Problem: Equatable, Sendable {
        case notInstalled, notSignedIn
        /// Projects none of the signed-in accounts could read, or GitHub was out of reach.
        case unreadable([String])
    }

    /// By worktree path.
    public var found: [String: PullRequest] = [:]
    public var problem: Problem?
}
