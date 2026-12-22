import Foundation

/// Finds folders someone worked in lately, for people and projects without git.
public enum FolderScanner {
    public static let recent: TimeInterval = 30 * 24 * 3600
    /// Keeps one huge folder from holding up the scan.
    private static let entryLimit = 50_000
    private static let skippedNames: Set<String> = ["node_modules", "venv", "__pycache__"]
    private static let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey, .contentModificationDateKey]

    /// Looks one level into Desktop, Documents and Downloads. Folders that hold a git repo are left out:
    /// their work is already listed as tasks.
    public static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser, repos: [URL],
                            now: Date = Date()) async -> [FolderWork] {
        // Loose files in Downloads were downloaded, not worked on.
        let places = [("Desktop", true), ("Documents", true), ("Downloads", false)]
        let taken = repos.map { $0.resolvingSymlinksInPath().path }
        return await withTaskGroup(of: FolderWork?.self) { group in
            for (name, countsLoose) in places {
                let place = home.appendingPathComponent(name)
                guard !taken.contains(place.resolvingSymlinksInPath().path) else { continue }
                let children = children(of: place)
                if countsLoose { group.addTask { loose(in: place, children: children, now: now) } }
                for child in children where isPlainFolder(child) {
                    let path = child.resolvingSymlinksInPath().path
                    guard !skippedNames.contains(child.lastPathComponent),
                          !taken.contains(where: { $0 == path || $0.hasPrefix(path + "/") }) else { continue }
                    group.addTask { folder(child, now: now) }
                }
            }
            return await group.reduce(into: []) { if let found = $1 { $0.append(found) } }
                .sorted { $0.latest.changedAt > $1.latest.changedAt }
        }
    }

    private static func folder(_ url: URL, now: Date) -> FolderWork? {
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys),
                                                          options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return nil }
        var files: [FolderWork.RecentFile] = []
        var names: [String] = []
        var seen = 0
        while seen < entryLimit, let entry = walker.nextObject() as? URL {
            seen += 1
            let name = entry.lastPathComponent
            names = names.prefix(walker.level - 1) + [name]
            if skippedNames.contains(name) { walker.skipDescendants(); continue }
            if let date = recentChange(of: entry, now: now) {
                files.append(.init(path: names.joined(separator: "/"), changedAt: date))
            }
        }
        guard !files.isEmpty else { return nil }
        return FolderWork(url: url, isLoose: false, files: files.sorted { $0.changedAt > $1.changedAt },
                          bytes: FolderSize.measure(url).total)
    }

    private static func loose(in place: URL, children: [URL], now: Date) -> FolderWork? {
        let files = children.compactMap { child in
            recentChange(of: child, now: now).map { FolderWork.RecentFile(path: child.lastPathComponent, changedAt: $0) }
        }
        guard !files.isEmpty else { return nil }
        let bytes = children.filter { !isPlainFolder($0) }.reduce(Int64(0)) { $0 + FolderSize.measure($1).total }
        return FolderWork(url: place, isLoose: true, files: files.sorted { $0.changedAt > $1.changedAt }, bytes: bytes)
    }

    /// Nil for folders, links, old files and the lock files Office leaves next to an open document.
    /// A package such as a Pages document counts as one file.
    private static func recentChange(of url: URL, now: Date) -> Date? {
        guard !url.lastPathComponent.hasPrefix("~$"), let values = try? url.resourceValues(forKeys: keys),
              values.isSymbolicLink != true, values.isDirectory != true || values.isPackage == true,
              let date = values.contentModificationDate, date <= now, now.timeIntervalSince(date) < recent
        else { return nil }
        return date
    }

    private static func isPlainFolder(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: keys) else { return false }
        return values.isDirectory == true && values.isPackage != true && values.isSymbolicLink != true
    }

    private static func children(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? []
    }
}
