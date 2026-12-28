import Foundation

public enum StorageScanner {
    public static func scan(_ work: WorkScan, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            openApps: Set<String> = []) async -> StorageScan {
        let worktrees = work.items.filter { $0.state != .missing }.map { URL(fileURLWithPath: $0.worktree.path) }
        let applications = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        let processes = ProcessScanner.all()
        let caches = CacheKind.allCases.map { ($0, $0.contents(home: home, openApps: openApps, processes: processes)) }

        let sizes = await measure(worktrees + applications + caches.flatMap(\.1))
        let sum = { (urls: [URL]) in urls.reduce(FolderSize.zero) { $0 + (sizes[$1.path] ?? .zero) } }
        return StorageScan(
            worktrees: Dictionary(worktrees.map { ($0.path, sum([$0]).freeable) }) { first, _ in first },
            caches: caches.map { CacheItem(kind: $0, bytes: sum($1).freeable) }
                .filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes },
            projects: sum(outermost(worktrees)).total,
            applications: sum(applications).total)
    }

    /// What deleting each of these folders would free.
    public static func sizes(of folders: [URL]) async -> [String: Int64] { await measure(folders).mapValues(\.freeable) }

    /// Drops folders that sit inside another one, so nothing is added twice.
    static func outermost(_ folders: [URL]) -> [URL] {
        let paths = Set(folders.map(\.path))
        return paths.sorted().filter { path in !paths.contains { path != $0 && path.hasPrefix($0 + "/") } }
            .map { URL(fileURLWithPath: $0) }
    }

    /// Four at a time: enough to keep an SSD busy without starving the rest of the Mac.
    static func measure(_ folders: [URL]) async -> [String: FolderSize] {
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
