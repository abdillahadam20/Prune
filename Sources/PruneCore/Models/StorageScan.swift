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

    /// Keeps the list true right after a cleanup, without measuring everything again.
    /// A cache stays listed only when some of it could not be deleted.
    public mutating func cleaned(_ kind: CacheKind, freed: Int64, isComplete: Bool) {
        caches = caches.compactMap { item in
            guard item.kind == kind else { return item }
            let left = item.bytes - freed
            return isComplete || left <= 0 ? nil : CacheItem(kind: kind, bytes: left)
        }
    }
}
