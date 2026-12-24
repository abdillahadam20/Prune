import Foundation

/// A folder most people never see, and how much room it takes.
public struct DiskFolder: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable {
        /// Refilled by the tool that owns it. The only kind Prune cleans.
        case cache(CacheKind)
        /// Downloads of a developer tool: versions, emulators, extensions. Removed from within that tool.
        case tool
        /// Settings and data. Only shown.
        case data
    }

    public struct Part: Equatable, Sendable {
        public var name: String
        public var bytes: Int64
        /// False for files and links, which have nothing to open.
        public var isFolder: Bool
    }

    /// Relative to the home folder, or to the disk when another disk is mapped. Empty for the files that lie loose on that disk.
    public var path: String
    public var kind: Kind
    /// What is directly inside, biggest first.
    public var parts: [Part]

    public var id: String { path }
    public var bytes: Int64 { parts.reduce(0) { $0 + $1.bytes } }
}
