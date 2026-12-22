import Foundation

/// Works out a worktree's state with read-only git commands.
public enum WorktreeInspector {
    /// The refs a finished branch ends up in: origin's default branch and its local twin,
    /// or main/master when the repo has no origin/HEAD.
    public static func baseRefs(ofRepo repo: URL) -> [String] {
        let exists = { (ref: String) in Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", ref + "^{commit}"], in: repo) }
        if let head = try? Shell.git(["symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD"], in: repo).trimmed,
           !head.isEmpty {
            let local = String(head.dropFirst("origin/".count))
            return head.hasPrefix("origin/") && exists(local) ? [head, local] : [head]
        }
        return ["origin/main", "origin/master", "main", "master"].filter(exists)
    }

    public static func inspect(_ worktree: Worktree, repo: URL, bases: [String],
                               processes: [RunningProcess] = []) -> WorkItem {
        let folder = URL(fileURLWithPath: worktree.path)
        let exists = FileManager.default.fileExists(atPath: worktree.path)
        let state: WorkState
        if worktree.isPrunable || !exists {
            state = .missing
        } else if worktree.isMain || bases.contains(where: { localName($0) == worktree.branch }) {
            state = .main
        } else if let branch = worktree.branch {
            state = branchState(branch: branch, head: worktree.head, repo: repo, bases: bases)
        } else {
            state = .detached
        }
        return WorkItem(repo: repo, worktree: worktree, state: state,
                        uncommittedFiles: exists ? uncommittedFiles(in: folder) : 0,
                        lastCommit: commitDate(worktree.head, repo: repo),
                        localOnlyFiles: exists && !worktree.isMain ? localOnlyFiles(in: folder, repo: repo) : [],
                        runningProgram: ProcessScanner.main(in: worktree.path, among: processes))
    }

    static func branchState(branch: String, head: String, repo: URL, bases: [String]) -> WorkState {
        guard let first = bases.first else { return .unmerged(ahead: nil) }
        if let base = bases.first(where: { Shell.gitSucceeds(["merge-base", "--is-ancestor", head, $0], in: repo) }) {
            // A branch nobody committed on also sits inside main, so ask the reflog whether
            // commits were made on it. Without a reflog, fall back to "moved past where main is".
            let hadCommits = madeCommits(branch: branch, repo: repo)
                ?? (head != (try? Shell.git(["rev-parse", base], in: repo))?.trimmed)
            return hadCommits ? .merged(into: base) : .noCommits
        }
        let ahead = (try? Shell.git(["rev-list", "--count", "\(first)..\(head)"], in: repo)).flatMap { Int($0.trimmed) }
        return .unmerged(ahead: ahead)
    }

    /// True when the branch's reflog shows commits made on it. Fast-forwards and pulls from
    /// main do not count: they bring in other people's work. Nil when there is no reflog.
    static func madeCommits(branch: String, repo: URL) -> Bool? {
        guard let log = try? Shell.git(["reflog", "show", "--format=%gs", "refs/heads/\(branch)", "--"], in: repo) else { return nil }
        let entries = log.split(separator: "\n")
        guard !entries.isEmpty else { return nil }
        return entries.contains(where: isOwnWork)
    }

    static func isOwnWork(_ reflogEntry: Substring) -> Bool {
        ["commit", "cherry-pick", "rebase", "revert"].contains { reflogEntry.hasPrefix($0) }
    }

    static func uncommittedFiles(in folder: URL) -> Int? {
        guard let status = try? Shell.git(["status", "--porcelain"], in: folder) else { return nil }
        return status.split(separator: "\n").count
    }

    /// Folders and files a build or install brings back.
    static let regenerable: Set<String> = [
        "node_modules", ".next", ".nuxt", ".turbo", ".svelte-kit", ".vite", ".parcel-cache", ".cache", ".swc",
        "dist", "build", "out", "coverage", "target", "vendor", "Pods", "DerivedData", ".build", ".gradle",
        ".venv", "venv", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".eslintcache",
        ".DS_Store", "next-env.d.ts",
    ]

    /// `git worktree remove` deletes ignored files without a word, so look for ones worth keeping:
    /// not regenerable, and missing from or different in the repo's own folder.
    static func localOnlyFiles(in folder: URL, repo: URL) -> [String]? {
        let list = ["ls-files", "--others", "--ignored", "--exclude-standard", "--directory", "-z"]
        guard let output = try? Shell.git(list, in: folder) else { return nil }
        return output.split(separator: "\0").map(String.init).filter { path in
            let name = URL(fileURLWithPath: path).lastPathComponent
            guard !regenerable.contains(name), !name.hasSuffix(".log"), !name.hasSuffix(".tsbuildinfo") else { return false }
            return !FileManager.default.contentsEqual(atPath: folder.appendingPathComponent(path).path,
                                                      andPath: repo.appendingPathComponent(path).path)
        }
    }

    static func commitDate(_ commit: String, repo: URL) -> Date? {
        guard !commit.isEmpty,
              let seconds = (try? Shell.git(["log", "-1", "--format=%ct", commit], in: repo)).flatMap({ TimeInterval($0.trimmed) })
        else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    private static func localName(_ ref: String) -> String {
        ref.hasPrefix("origin/") ? String(ref.dropFirst("origin/".count)) : ref
    }
}
