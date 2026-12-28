import Foundation

/// Finds folders someone worked in lately, for people and projects without git.
public enum FolderScanner {
    public static let recent: TimeInterval = 30 * 24 * 3600
    /// Keeps one huge folder from holding up the scan.
    private static let entryLimit = 200_000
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
            return await sorted(group).filter { !$0.files.isEmpty }
        }
    }

    /// Looks at one folder the user chose. Prune finds out itself what is git and what is not:
    /// projects are listed as projects, every other folder directly inside as one piece of work.
    /// Projects in `known`, from a scan just before this one, are not read again.
    public static func scan(chosen root: URL, known: [WorkItem] = [], home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            now: Date = Date()) async -> ChosenFolder {
        guard isPlainFolder(root) else { return ChosenFolder(url: root, isReachable: false, repos: [], folders: []) }
        let repos = RepoFinder.repos(under: root)
        // Another scan of Prune's own may be running git in these folders.
        let processes = ProcessScanner.all().filter { $0.name != "git" }
        let mains = Dictionary(known.filter(\.worktree.isMain).map { ($0.repo.path, $0) }) { first, _ in first }
        let items: [WorkItem] = await withTaskGroup(of: WorkItem?.self) { group in
            for repo in repos {
                if let item = mains[repo.path] { group.addTask { item } } else { group.addTask { WorkScanner.inspectMain(repo: repo, processes: processes) } }
            }
            return await group.reduce(into: []) { if let item = $1 { $0.append(item) } }
        }
        var chosen = ChosenFolder(url: root, isReachable: true, repos: items, folders: [])
        guard !hasGit(root) else { return chosen }
        let taken = repos.map { $0.resolvingSymlinksInPath().path }
        // App data would drown the work when someone picks their whole home folder.
        let isHome = root.resolvingSymlinksInPath().path == home.resolvingSymlinksInPath().path
        let skipped = isHome ? skippedNames.union(["Library", "Applications"]) : skippedNames
        chosen.folders = await withTaskGroup(of: FolderWork?.self) { group in
            let children = children(of: root, home: home)
            group.addTask { loose(in: root, children: children, now: now) }
            for child in children where !skipped.contains(child.lastPathComponent) && isPlainFolder(child) && !hasGit(child) {
                let path = child.resolvingSymlinksInPath().path
                guard !taken.contains(where: { $0.hasPrefix(path + "/") }) else { continue }
                group.addTask { folder(child, now: now) }
            }
            return await sorted(group)
        }
        return chosen
    }

    /// The same folder as it is now; nil when it is empty or gone.
    static func again(_ work: FolderWork, now: Date = Date()) -> FolderWork? {
        work.isLoose ? loose(in: work.url, children: children(of: work.url), now: now) : folder(work.url, now: now)
    }

    /// Everything lying directly in a place, without its folders and hidden files.
    static func looseFiles(in place: URL) -> [URL] {
        children(of: place).filter { !isPlainFolder($0) }
    }

    private static func sorted(_ group: TaskGroup<FolderWork?>) async -> [FolderWork] {
        await group.reduce(into: []) { if let found = $1 { $0.append(found) } }
            .sorted { $0.latest.changedAt > $1.latest.changedAt }
    }

    /// A `.git` file marks a linked worktree, which its own project already lists.
    private static func hasGit(_ folder: URL) -> Bool {
        FileManager.default.fileExists(atPath: folder.appendingPathComponent(".git").path)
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
            if let date = change(of: entry, now: now) {
                files.append(.init(path: names.joined(separator: "/"), changedAt: date))
            }
        }
        return work(url, isLoose: false, files: files, now: now) { FolderSize.measure(url).total }
    }

    private static func loose(in place: URL, children: [URL], now: Date) -> FolderWork? {
        let files = children.compactMap { child in
            change(of: child, now: now).map { FolderWork.RecentFile(path: child.lastPathComponent, changedAt: $0) }
        }
        return work(place, isLoose: true, files: files, now: now) {
            children.filter { !isPlainFolder($0) }.reduce(0) { $0 + FolderSize.measure($1).total }
        }
    }

    private static func work(_ url: URL, isLoose: Bool, files: [FolderWork.RecentFile], now: Date,
                             bytes: () -> Int64) -> FolderWork? {
        let files = files.sorted { $0.changedAt > $1.changedAt }
        guard let latest = files.first else { return nil }
        return FolderWork(url: url, isLoose: isLoose, files: files.filter { now.timeIntervalSince($0.changedAt) < recent },
                          latest: latest, bytes: bytes())
    }

    /// Nil for folders, links and the lock files Office leaves next to an open document.
    /// A package such as a Pages document counts as one file.
    private static func change(of url: URL, now: Date) -> Date? {
        guard !url.lastPathComponent.hasPrefix("~$"), let values = try? url.resourceValues(forKeys: keys),
              values.isSymbolicLink != true, values.isDirectory != true || values.isPackage == true,
              let date = values.contentModificationDate, date <= now
        else { return nil }
        return date
    }

    private static func isPlainFolder(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: keys) else { return false }
        return values.isDirectory == true && values.isPackage != true && values.isSymbolicLink != true
    }

    private static func children(of folder: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)) ?? [])
            .filter { !OffLimits.isMediaFolder($0, home: home) }
    }
}
