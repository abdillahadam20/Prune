import Foundation

public struct CacheItem: Equatable, Sendable {
    public var kind: CacheKind
    /// What cleaning it now would free, without caches of apps that are open.
    public var bytes: Int64
}

/// Where the disk space goes, in bytes.
public struct StorageScan: Equatable, Sendable {
    public var worktrees: [String: Int64]
    public var caches: [CacheItem]
    public var projects: Int64
    public var applications: Int64

    public var cacheTotal: Int64 { caches.reduce(0) { $0 + $1.bytes } }
}
