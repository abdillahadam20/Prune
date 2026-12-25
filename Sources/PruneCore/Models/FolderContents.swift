import Foundation

/// One file or folder lying directly in a folder the user opened.
public struct FolderEntry: Equatable, Sendable, Identifiable {
    public enum Kind: String, CaseIterable, Sendable {
        case folder, installer, video, picture, document, archive, other
    }

    /// Why entries are shown together. Each one is only in the first group that fits, so no size counts twice.
    public enum Group: String, CaseIterable, Sendable {
        case installer
        /// The same file again. The other one stays.
        case twin
        /// An archive next to a folder or app of the same name.
        case unpacked
        case screenshot
        case untouched
        case rest
    }

    /// Why it cannot be picked. It is still listed, because it takes space.
    public enum Blocker: Sendable {
        /// It holds a git project, or lies in one.
        case project
        /// It belongs to macOS, or is a folder every Mac has.
        case system
        /// It, or something in it, is only in iCloud. It takes no space here, and deleting it would delete it everywhere.
        case cloud
        /// Part of it cannot be read, so nobody can tell what would go along.
        case unreadable
    }

    public var url: URL
    public var kind: Kind
    public var group: Group = .rest
    public var bytes: Int64
    /// Of a folder: the newest change inside.
    public var changedAt: Date
    /// The last time it was added, changed or opened, as far as macOS knows.
    public var touchedAt: Date
    /// Files inside a folder; nil for a file.
    public var fileCount: Int?
    /// The one that stays, for a `twin`.
    public var twin: URL?
    /// Kept in iCloud only. Reading it would download it.
    public var isInCloud = false
    public var blocker: Blocker?

    public var id: String { url.path }
    public var name: String { url.lastPathComponent }
}

/// What lies in a folder, without hidden files.
public struct FolderContents: Equatable, Sendable {
    public var url: URL
    /// False when it is gone, its disk is not connected, or macOS does not let Prune look.
    public var isReadable: Bool
    /// Biggest first.
    public var entries: [FolderEntry]

    public var bytes: Int64 { entries.reduce(0) { $0 + $1.bytes } }
}
