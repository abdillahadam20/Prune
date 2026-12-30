import Foundation

/// Works out a worktree's state with read-only git commands.
public enum WorktreeInspector {
    /// The refs a finished branch ends up in: origin's default branch and its local twin,
    /// or main/master when the repo has no origin/HEAD.
    public static func baseRefs(ofRepo repo: URL) -> [String] {
        let exists = { (ref: String) in Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", ref + "^{commit}"], in: repo) }
        if let head = try? Shell.git(["symbolic-ref", "--quiet", "--short", "refs/remotes/origin/HEAD"], in: repo).trimmed,
           // Git would take a name that starts with a dash for an option.
           !head.isEmpty, !head.hasPrefix("-"), !head.hasPrefix("origin/-") {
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
        let uncommitted = exists ? uncommittedFiles(in: folder) : 0
        let isInMain = switch state { case .merged, .noCommits: true; default: false }
        var item = WorkItem(repo: repo, worktree: worktree, state: state,
                            uncommittedFiles: uncommitted,
                            lastCommit: commitDate(worktree.head, repo: repo),
                            localOnlyFiles: exists && !worktree.isMain ? localOnlyFiles(in: folder, repo: repo) : [],
                            runningProgram: ProcessScanner.main(in: worktree.path, among: processes),
                            createdAt: exists ? try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate : nil,
                            hasOnlyMainFiles: isInMain && uncommitted != 0 && hasOnlyMainFiles(folder, base: bases.first))
        if state == .main, let branch = worktree.branch, !longLived.contains(branch), !bases.contains(where: { localName($0) == branch }) {
            item.ownBranch = branchState(branch: branch, head: worktree.head, repo: repo, bases: bases)
        }
        if state == .detached { item.holder = holder(of: worktree.head, repo: repo, bases: bases) }
        return item
    }

    /// Branches that are merged again and again, and still not finished.
    private static let longLived: Set<String> = ["main", "master", "trunk", "develop", "development", "dev", "staging"]

    /// The main version or a branch that has this commit, first the one that ends in it.
    static func holder(of head: String, repo: URL, bases: [String]) -> CommitHolder? {
        guard !head.isEmpty else { return nil }
        if let base = bases.first(where: { Shell.gitSucceeds(["merge-base", "--is-ancestor", head, $0], in: repo) }) { return .main(base) }
        for question in ["--points-at", "--contains"] {
            let names = try? Shell.git(["for-each-ref", "--count=1", "--format=%(refname:lstrip=2)", question, head, "refs/heads"], in: repo)
            if let name = names?.trimmed, !name.isEmpty { return .branch(name) }
        }
        return nil
    }

    /// True when every uncommitted file was in `base` exactly like this at some time, so git still has it.
    /// Anything unusual, such as a deleted file or a link, counts as no.
    static func hasOnlyMainFiles(_ folder: URL, base: String?) -> Bool {
        guard let base, let status = try? Shell.gitStatus(["-z", "--untracked-files=all"], in: folder) else { return false }
        let entries = status.split(separator: "\0")
        guard !entries.isEmpty, entries.count <= 300, entries.allSatisfy({ ["??", " M", "M ", "MM", "A ", "AM"].contains($0.prefix(2)) }) else { return false }
        let paths = entries.map { String($0.dropFirst(3)) }
        let isPlain = { (path: String) in
            (try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(path).path))?[.type] as? FileAttributeType == .typeRegular
        }
        // As they are on disk: a filter is a program the project names.
        guard paths.allSatisfy(isPlain), let hashes = try? Shell.git(["hash-object", "--no-filters", "--"] + paths, in: folder).split(separator: "\n"),
              hashes.count == paths.count,
              let log = try? Shell.git(["--literal-pathspecs", "log", "--first-parent", "--diff-merges=first-parent", "--format=", "--raw", "--no-abbrev", "--no-renames", "-z",
                                        base, "--"] + paths, in: folder) else { return false }
        // ":100644 100644 <old> <new> M" and then the path.
        let words = log.split(separator: "\0").map(String.init)
        var known: Set<String> = []
        for (entry, path) in zip(words, words.dropFirst()) where entry.hasPrefix(":") {
            let parts = entry.split(separator: " ")
            if parts.count == 5 { known.insert(parts[3] + " " + path) }
        }
        return zip(hashes, paths).allSatisfy { known.contains($0 + " " + $1) }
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
        guard let status = try? Shell.gitStatus(in: folder) else { return nil }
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
