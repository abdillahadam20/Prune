import Foundation

public struct WorkScan: Sendable {
    public var repos: [URL]
    public var items: [WorkItem]
}

/// Finds every repo under the given folders and inspects each of their worktrees.
public enum WorkScanner {
    public static func scan(roots: [URL]) async -> WorkScan {
        // A chosen folder can sit inside another root.
        let found = roots.flatMap { RepoFinder.repos(under: $0) }
        let repos = Dictionary(found.map { ($0.path, $0) }) { first, _ in first }.values.sorted { $0.path < $1.path }
        let processes = ProcessScanner.all()
        var items = await withTaskGroup(of: [WorkItem].self) { group in
            for repo in repos {
                group.addTask { inspect(repo: repo, processes: processes) }
            }
            return await group.reduce(into: []) { $0 += $1 }
        }
        let folders = items.map(\.worktree.path)
        let servers = ServerScanner.scan(processes, in: folders)
        for index in items.indices { items[index].servers = ServerScanner.servers(in: folders[index], among: servers, folders: folders) }
        return WorkScan(repos: repos, items: items.sorted { $0.worktree.path < $1.worktree.path })
    }

    public static func inspect(repo: URL, processes: [RunningProcess] = ProcessScanner.all()) -> [WorkItem] {
        guard let worktrees = try? WorktreeScanner.worktrees(ofRepo: repo) else { return [] }
        let bases = WorktreeInspector.baseRefs(ofRepo: repo)
        return worktrees.map { WorktreeInspector.inspect($0, repo: repo, bases: bases, processes: processes) }
    }
}
