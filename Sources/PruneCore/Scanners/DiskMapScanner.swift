import Foundation

/// Measures the hidden folders in the home folder and the parts of Library that grow.
public enum DiskMapScanner {
    /// Named one by one: other Library folders hold mail, contacts or data of single apps,
    /// and only looking inside them makes macOS ask the user for permission.
    private static let library = ["Application Support", "Developer", "Android", "pnpm", "Java", "Python", "Logs", "Fonts", "org.swift.swiftpm"]
    private static let tools: Set<String> = [
        ".android", ".bun", ".cargo", ".cocoapods", ".colima", ".deno", ".docker", ".gem", ".gradle", ".m2", ".npm", ".nvm",
        ".orbstack", ".pub-cache", ".pyenv", ".rbenv", ".rustup", ".sdkman", ".swiftpm", ".vscode",
        "Library/Android", "Library/Developer", "Library/pnpm",
    ]

    public static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser) async -> [DiskFolder] {
        let caches = Dictionary(uniqueKeysWithValues: CacheKind.allCases.map { ($0.path, $0) })
        let hidden = ((try? FileManager.default.contentsOfDirectory(atPath: home.path)) ?? [])
            .filter { $0.hasPrefix(".") && $0 != ".Trash" }
        let paths = Set(hidden + library.map { "Library/" + $0 } + caches.keys).sorted()

        // Every child is measured on its own, so the parts are known and a big folder does not block one thread.
        var work: [(folder: String, child: URL)] = []
        for path in paths {
            let folder = home.appendingPathComponent(path)
            guard isFolder(folder) else { continue }
            for child in children(of: folder) {
                // A cache inside another folder is an entry of its own.
                guard caches[path + "/" + child.lastPathComponent] == nil else { continue }
                work.append((path, child))
            }
        }
        let parts = await measure(work)
        return parts.map { path, parts in
            let kind: DiskFolder.Kind = caches[path].map { .cache($0) } ?? (tools.contains(path) ? .tool : .data)
            return DiskFolder(path: path, kind: kind, parts: sorted(parts))
        }
        .filter { $0.bytes > 0 }
        .sorted { ($0.bytes, $1.path) > ($1.bytes, $0.path) }
    }

    /// What macOS keeps on every disk for itself, and the Trash.
    private static let diskParts: Set<String> = [
        ".Spotlight-V100", ".fseventsd", ".Trashes", ".DocumentRevisions-V100", ".TemporaryItems", ".PKInstallSandboxManager",
        ".PKInstallSandboxManager-SystemSoftware", ".com.apple.timemachine.donotpresent", "System Volume Information", "$RECYCLE.BIN",
    ]

    /// Every folder at the top of a disk that is not the startup disk. All of it is the user's own, so none of it can be cleaned.
    /// A home folder that was moved to this disk is left out: the map of the startup disk covers it, without its guarded parts.
    public static func scan(disk: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) async -> [DiskFolder] {
        let isHome = { (url: URL) in url.standardizedFileURL.path == home.standardizedFileURL.path }
        let top = children(of: disk).filter { !diskParts.contains($0.lastPathComponent) && !isHome($0) }
        var work: [(folder: String, child: URL)] = []
        for item in top {
            guard isFolder(item) else { work.append(("", item)); continue }
            for child in children(of: item) where !isHome(child) {
                work.append((item.lastPathComponent, child))
            }
        }
        return await measure(work).map { DiskFolder(path: $0, kind: .data, parts: sorted($1)) }
            .filter { $0.bytes > 0 }
            .sorted { ($0.bytes, $1.path) > ($1.bytes, $0.path) }
    }

    /// What is directly inside any folder, biggest first.
    public static func contents(of folder: URL) async -> [DiskFolder.Part] {
        return sorted(await measure(children(of: folder).map { ("", $0) })[""] ?? [])
    }

    /// Without what is off limits, so nothing after this looks at it.
    private static func children(of folder: URL) -> [URL] {
        guard !OffLimits.contains(folder) else { return [] }
        return ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { !OffLimits.contains($0) }
    }

    private static func sorted(_ parts: [DiskFolder.Part]) -> [DiskFolder.Part] {
        parts.sorted { ($0.bytes, $1.name) > ($1.bytes, $0.name) }
    }

    private static func measure(_ work: [(folder: String, child: URL)]) async -> [String: [DiskFolder.Part]] {
        var waiting = work.makeIterator()
        return await withTaskGroup(of: (String, DiskFolder.Part).self) { group in
            func next() {
                guard let (folder, child) = waiting.next() else { return }
                group.addTask(priority: .utility) {
                    (folder, .init(name: child.lastPathComponent, bytes: FolderSize.measure(child).total, isFolder: isFolder(child)))
                }
            }
            for _ in 0..<4 { next() }
            var parts: [String: [DiskFolder.Part]] = [:]
            while let (folder, part) = await group.next() {
                if part.bytes > 0 { parts[folder, default: []].append(part) }
                next()
            }
            return parts
        }
    }

    private static func isFolder(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]) else { return false }
        return values.isDirectory == true && values.isSymbolicLink != true
    }
}
