import Foundation

public enum WorkDetailsScanner {
    public static func details(of item: WorkItem) -> WorkDetails {
        let folder = URL(fileURLWithPath: item.worktree.path)
        guard FileManager.default.fileExists(atPath: folder.path) else {
            return WorkDetails(commits: commits(of: item), files: [], programs: [], createdAt: nil)
        }
        let status = try? Shell.gitStatus(["-z"], in: folder)
        return WorkDetails(commits: commits(of: item), files: status.map(parse(status:)),
                           localFiles: (item.localOnlyFiles ?? []).map { LocalFile(path: $0, kind: LocalFileScanner.kind(of: $0, in: folder)) },
                           programs: ProcessScanner.programs(in: folder.path, among: ProcessScanner.all()),
                           createdAt: try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate)
    }

    private static func commits(of item: WorkItem) -> [WorkDetails.Commit] {
        let head = item.worktree.head
        guard !head.isEmpty else { return [] }
        let format = "--format=%H%x1f%ct%x1f%s"
        switch item.state {
        case .noCommits: return []
        case .main: return parse(log: (try? Shell.git(["log", format, "--max-count=10", head], in: item.repo)) ?? "")
        case .unmerged, .detached:
            guard let base = WorktreeInspector.baseRefs(ofRepo: item.repo).first else { return [] }
            return parse(log: (try? Shell.git(["log", format, "--max-count=200", "\(base)..\(head)"], in: item.repo)) ?? "")
        case .merged, .missing:
            // Main already holds these, so the branch's own history tells which ones were made here.
            guard let branch = item.worktree.branch,
                  let reflog = try? Shell.git(["reflog", "show", "--format=%H%x1f%gs", "refs/heads/\(branch)", "--"], in: item.repo)
            else { return [] }
            var own: Set<String> = []
            for line in reflog.split(separator: "\n") {
                let parts = line.split(separator: "\u{1f}", maxSplits: 1)
                if parts.count == 2, WorktreeInspector.isOwnWork(parts[1]) { own.insert(String(parts[0])) }
            }
            let log = (try? Shell.git(["log", format, "--max-count=200", head], in: item.repo)) ?? ""
            return parse(log: log).filter { own.contains($0.hash) }
        }
    }

    static func parse(log: String) -> [WorkDetails.Commit] {
        log.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\u{1f}", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, let seconds = TimeInterval(parts[1]) else { return nil }
            return .init(hash: String(parts[0]), date: Date(timeIntervalSince1970: seconds), subject: String(parts[2]))
        }
    }

    /// Reads `git status --porcelain -z`: "XY path", and after a rename also the old path.
    static func parse(status: String) -> [WorkDetails.ChangedFile] {
        var files: [WorkDetails.ChangedFile] = []
        var entries = status.split(separator: "\0").makeIterator()
        while let entry = entries.next() {
            guard entry.count > 3 else { continue }
            let code = entry.prefix(2)
            if code.contains("R") || code.contains("C") { _ = entries.next() }
            let kind: WorkDetails.ChangedFile.Kind =
                code == "??" || code.contains("A") ? .added : code.contains("D") ? .deleted : .changed
            files.append(.init(path: String(entry.dropFirst(3)), kind: kind))
        }
        return files
    }
}
