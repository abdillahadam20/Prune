import Foundation

/// One file or folder that cleaning a cache would remove.
public struct CacheEntry: Equatable, Sendable, Identifiable {
    public var name: String
    public var bytes: Int64
    public var id: String { name }
}

public enum CacheContentsScanner {
    /// The biggest first. Only what would go now, so it adds up to what the Clean screen says.
    public static func scan(_ kind: CacheKind, home: URL = FileManager.default.homeDirectoryForCurrentUser, openApps: Set<String>) async -> [CacheEntry] {
        let contents = kind.contents(home: home, openApps: openApps, processes: ProcessScanner.all())
        let sizes = await StorageScanner.measure(contents)
        return contents.map { CacheEntry(name: $0.lastPathComponent, bytes: sizes[$0.path]?.freeable ?? 0) }
            .filter { $0.bytes > 0 }.sorted { ($1.bytes, $0.name) < ($0.bytes, $1.name) }
    }
}
