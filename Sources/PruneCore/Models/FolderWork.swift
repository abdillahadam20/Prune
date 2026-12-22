import Foundation

/// Work that is not under git: a folder whose files changed recently.
/// Nothing here says when it is finished, so Prune shows it and never deletes it.
public struct FolderWork: Equatable, Sendable {
    public struct RecentFile: Equatable, Sendable {
        /// Relative to the folder.
        public var path: String
        public var changedAt: Date
    }

    public var url: URL
    /// Files lying directly in a place such as the Desktop, instead of a folder of their own.
    public var isLoose: Bool
    /// Changed within `FolderScanner.recent`, newest first. Never empty.
    public var files: [RecentFile]
    public var bytes: Int64

    public var latest: RecentFile { files[0] }
}
