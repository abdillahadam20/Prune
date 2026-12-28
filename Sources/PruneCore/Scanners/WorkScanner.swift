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
        // First the worktrees of every project, then all of those together: one project alone can have dozens.
        let worktrees = await each(repos) { repo -> [(repo: URL, bases: [String], worktree: Worktree)] in
            guard let found = try? WorktreeScanner.worktrees(ofRepo: repo) else { return [] }
            let bases = WorktreeInspector.baseRefs(ofRepo: repo)
            return found.map { (repo, bases, $0) }
        }
        var items = await each(worktrees.flatMap { $0 }) { WorktreeInspector.inspect($0.worktree, repo: $0.repo, bases: $0.bases, processes: processes) }
        let folders = items.map(\.worktree.path)
        let servers = ServerScanner.scan(processes, in: folders)
        for index in items.indices { items[index].servers = ServerScanner.servers(in: folders[index], among: servers, folders: folders) }
        return WorkScan(repos: repos, items: items.sorted { $0.worktree.path < $1.worktree.path })
    }

    /// Six at a time. Git waits for the disk most of the time, but more at once would slow the Mac down.
    private static func each<Job: Sendable, Answer: Sendable>(_ jobs: [Job], _ work: @escaping @Sendable (Job) -> Answer) async -> [Answer] {
        await withTaskGroup(of: Answer.self) { group in
            var waiting = jobs.makeIterator()
            for _ in 0..<6 { if let job = waiting.next() { group.addTask { work(job) } } }
            var found: [Answer] = []
            while let answer = await group.next() {
                found.append(answer)
                if let job = waiting.next() { group.addTask { work(job) } }
            }
            return found
        }
    }

    /// Only the project's own folder, without its other worktrees.
    static func inspectMain(repo: URL, processes: [RunningProcess]) -> WorkItem? {
        guard let main = try? WorktreeScanner.worktrees(ofRepo: repo).first(where: \.isMain) else { return nil }
        return WorktreeInspector.inspect(main, repo: repo, bases: WorktreeInspector.baseRefs(ofRepo: repo), processes: processes)
    }

    public static func inspect(repo: URL, processes: [RunningProcess] = ProcessScanner.all()) -> [WorkItem] {
        guard let worktrees = try? WorktreeScanner.worktrees(ofRepo: repo) else { return [] }
        let bases = WorktreeInspector.baseRefs(ofRepo: repo)
        return worktrees.map { WorktreeInspector.inspect($0, repo: repo, bases: bases, processes: processes) }
    }
}
