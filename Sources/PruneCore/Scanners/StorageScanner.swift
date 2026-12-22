import Foundation

public enum StorageScanner {
    /// The only folders Prune may ever offer to clean. Each is refilled by the tool that owns it.
    static let cacheFolders: [(name: String, path: String)] = [
        ("Cache app", "Library/Caches"),
        ("Gradle", ".gradle/caches"),
        ("pnpm", "Library/pnpm/store"),
        ("npm", ".npm/_cacache"),
    ]

    public static func scan(_ work: WorkScan, home: URL = FileManager.default.homeDirectoryForCurrentUser) async -> StorageScan {
        let worktrees = work.items.filter { $0.state != .missing }.map { URL(fileURLWithPath: $0.worktree.path) }
        let caches = cacheFolders.map { home.appendingPathComponent($0.path) }
        let applications = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]

        let sizes = await measure(worktrees + caches + applications)
        let size = { (url: URL) in sizes[url.path] ?? .zero }
        return StorageScan(
            worktrees: Dictionary(worktrees.map { ($0.path, size($0).freeable) }) { first, _ in first },
            caches: zip(cacheFolders, caches).map { CacheItem(name: $0.name, folder: $1, bytes: size($1).freeable) }
                .filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes },
            projects: outermost(worktrees).reduce(FolderSize.zero) { $0 + size($1) }.total,
            applications: applications.reduce(FolderSize.zero) { $0 + size($1) }.total)
    }

    /// Drops folders that sit inside another one, so nothing is added twice.
    static func outermost(_ folders: [URL]) -> [URL] {
        let paths = Set(folders.map(\.path))
        return paths.sorted().filter { path in !paths.contains { path != $0 && path.hasPrefix($0 + "/") } }
            .map { URL(fileURLWithPath: $0) }
    }

    /// Four at a time: enough to keep an SSD busy without starving the rest of the Mac.
    private static func measure(_ folders: [URL]) async -> [String: FolderSize] {
        var waiting = Array(Set(folders)).makeIterator()
        return await withTaskGroup(of: (String, FolderSize).self) { group in
            func next() {
                guard let folder = waiting.next() else { return }
                group.addTask(priority: .utility) { (folder.path, FolderSize.measure(folder)) }
            }
            for _ in 0..<4 { next() }
            var sizes: [String: FolderSize] = [:]
            while let (path, size) = await group.next() {
                sizes[path] = size
                next()
            }
            return sizes
        }
    }
}
