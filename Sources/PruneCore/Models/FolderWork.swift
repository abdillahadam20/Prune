import Foundation

/// Work that is not under git: a folder whose files changed recently.
/// Nothing here says when it is finished, so Prune never picks it: only the user can.
public struct FolderWork: Equatable, Sendable {
    public struct RecentFile: Equatable, Sendable {
        /// Relative to the folder.
        public var path: String
        public var changedAt: Date
    }

    public var url: URL
    /// Files lying directly in a place such as the Desktop, instead of a folder of their own.
    public var isLoose: Bool
    /// Changed within `FolderScanner.recent`, newest first.
    public var files: [RecentFile]
    /// The newest file, however old.
    public var latest: RecentFile
    public var bytes: Int64
}

/// A folder the user asked Prune to check, with what was found in it.
public struct ChosenFolder: Equatable, Sendable {
    public var url: URL
    /// False when it was moved, deleted, or sits on a disk that is not connected.
    public var isReachable: Bool
    /// The main folder of every git project inside. Their worktrees are listed as tasks.
    public var repos: [WorkItem]
    /// Everything that is not under git, old work included.
    public var folders: [FolderWork]
}
