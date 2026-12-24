import Foundation

/// Reads a project's commits from the copy on this Mac. It never fetches, so GitHub and GitLab projects work alike.
public enum HistoryScanner {
    /// Bigger changes are not worth drawing line by line.
    public static let largestDiff = 20_000

    private static func git(_ arguments: [String], in repo: URL) throws -> String {
        // The user's own diff tools and colours would garble the output. A partial clone would download what is missing.
        let settings = ["-c", "color.ui=false", "-c", "log.showSignature=false", "-c", "core.quotePath=false"]
        return try Shell.run("/usr/bin/git", settings + arguments, in: repo,
                             environment: Shell.gitEnvironment.merging(["GIT_NO_LAZY_FETCH": "1"]) { $1 })
    }

    private static let line = "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%D%x1f%s"

    /// Every branch, newest first. Nil when git cannot read the project.
    public static func commits(in repo: URL, limit: Int) -> [Commit]? {
        let everything = ["log", "--date-order", "--decorate=full", "--max-count=\(limit)", line, "--branches", "--remotes", "--tags"]
        // A new project has no HEAD yet, and asking for it would fail.
        let hasHead = Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", "HEAD"], in: repo)
        return (try? git(everything + (hasHead ? ["HEAD"] : []) + ["--"], in: repo)).map(parse(log:))
    }

    static func parse(log: String) -> [Commit] {
        var commits: [Commit] = []
        for line in log.split(separator: "\n") {
            let parts = line.split(separator: "\u{1f}", maxSplits: 5, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 6, let seconds = TimeInterval(parts[2]) else {
                // " 3 files changed, 48 insertions(+)" belongs to the commit above it.
                if line.hasPrefix(" "), !commits.isEmpty { commits[commits.count - 1].fileCount = line.split(separator: " ").first.flatMap { Int($0) } }
                continue
            }
            commits.append(Commit(hash: parts[0], parents: parts[1].split(separator: " ").map(String.init), author: parts[3],
                                  date: Date(timeIntervalSince1970: seconds), subject: parts[5],
                                  refs: parts[4].components(separatedBy: ", ").compactMap(ref)))
        }
        return commits
    }

    private static func ref(_ text: String) -> Commit.Ref? {
        let name = text.replacingOccurrences(of: "HEAD -> ", with: "").replacingOccurrences(of: "tag: ", with: "")
        if name.hasPrefix("refs/heads/") { return .init(name: String(name.dropFirst(11)), kind: .branch) }
        if name.hasPrefix("refs/tags/") { return .init(name: String(name.dropFirst(10)), kind: .tag) }
        if name.hasPrefix("refs/remotes/"), !name.hasSuffix("/HEAD") { return .init(name: String(name.dropFirst(13)), kind: .remote) }
        return nil
    }

    // MARK: One branch

    /// Every branch with the number of commits the main one does not have. Nil when git cannot read the project.
    public static func lines(in repo: URL) -> [BranchLine]? {
        guard let branches = BranchScanner.branches(in: repo),
              let refs = try? git(["for-each-ref", "--format=%(objectname) %(refname)", "refs/heads", "refs/remotes"], in: repo) else { return nil }
        var tips: [String: String] = [:]
        for ref in refs.split(separator: "\n") {
            let parts = ref.split(separator: " ", maxSplits: 1).map(String.init)
            if parts.count == 2 { tips[parts[1]] = parts[0] }
        }
        let bases = WorktreeInspector.baseRefs(ofRepo: repo)
        let mains = Set(bases.map { $0.hasPrefix("origin/") ? String($0.dropFirst(7)) : $0 })
        // One trip for all branches: asking git per branch takes seconds in a project with hundreds.
        let outside = bases.isEmpty ? "" : (try? git(["rev-list", "--parents", "--branches", "--remotes", "--not"] + bases + ["--"], in: repo)) ?? ""
        let ahead = commitsBehind(tips: Set(tips.values), parents: outside)
        return branches.compactMap { branch in
            guard let tip = tips[branch.ref] else { return nil }
            return BranchLine(branch: branch, tip: tip, ahead: ahead[tip] ?? 0, isMain: mains.contains(branch.name))
        }
    }

    /// How many of the listed commits each tip leads to.
    static func commitsBehind(tips: Set<String>, parents: String) -> [String: Int] {
        var number: [Substring: Int] = [:]
        let rows = parents.split(separator: "\n").map { $0.split(separator: " ") }
        for (index, row) in rows.enumerated() { number[row[0]] = index }
        let links = rows.map { $0.dropFirst().compactMap { number[$0] } }
        var seenBy = [Int](repeating: -1, count: rows.count)
        var result: [String: Int] = [:]
        for (turn, tip) in tips.enumerated() {
            guard let start = number[Substring(tip)] else { continue }
            var (waiting, count) = ([start], 0)
            seenBy[start] = turn
            while let next = waiting.popLast() {
                count += 1
                for parent in links[next] where seenBy[parent] != turn {
                    seenBy[parent] = turn
                    waiting.append(parent)
                }
            }
            result[tip] = count
        }
        return result
    }

    /// The commits of one branch, newest first, and where it left the main one.
    /// A branch without commits of its own shows the line it is on instead.
    public static func commits(of line: BranchLine, in repo: URL, limit: Int) -> (own: [Commit], start: Commit?)? {
        let options = ["--topo-order", "--decorate=full", "--max-count=\(limit)", Self.line]
        guard line.ahead > 0, !line.isMain else {
            return (try? git(["log", "--first-parent"] + options + [line.tip, "--"], in: repo)).map { (parse(log: $0), nil) }
        }
        let bases = WorktreeInspector.baseRefs(ofRepo: repo)
        let range = [line.tip, "--not"] + bases + ["--"]
        // A partial clone lacks the files to count, and the commits are still worth showing.
        guard let log = (try? git(["log", "--shortstat"] + options + range, in: repo)) ?? (try? git(["log"] + options + range, in: repo)) else { return nil }
        let start = (try? git(["merge-base", line.tip] + bases, in: repo).trimmed).flatMap { base in
            (try? git(["log", "--decorate=full", "--max-count=1", Self.line, base, "--"], in: repo)).flatMap { parse(log: $0).first }
        }
        return (parse(log: log), start)
    }

    /// Commits that no server has, as far as this Mac knows. Empty for a project without one.
    public static func unpushed(in repo: URL) -> Set<String> {
        guard let remotes = try? git(["remote"], in: repo), !remotes.trimmed.isEmpty,
              let list = try? git(["rev-list", "--branches", "--not", "--remotes", "--"], in: repo) else { return [] }
        return Set(list.split(separator: "\n").map(String.init))
    }

    // MARK: One commit

    public static func details(of hash: String, in repo: URL) -> CommitDetails? {
        guard let text = try? git(["show", "-s", "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%s%x1f%b", hash, "--"], in: repo) else { return nil }
        let parts = text.split(separator: "\u{1f}", maxSplits: 5, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 6, let seconds = TimeInterval(parts[2]) else { return nil }
        let files = (try? git(["show", "--first-parent", "--format=", "--numstat", "-z", "-M", "--no-ext-diff", "--no-textconv", hash, "--"], in: repo)) ?? ""
        return CommitDetails(hash: parts[0], author: parts[3], date: Date(timeIntervalSince1970: seconds), subject: parts[4],
                             body: parts[5].trimmed, isMerge: parts[1].contains(" "), files: parse(numstat: files),
                             page: page(of: hash, in: repo), branches: branches(with: parts[0], in: repo))
    }

    static func branches(with hash: String, in repo: URL) -> [String] {
        let list = (try? git(["for-each-ref", "--contains", hash, "--format=%(refname)", "refs/heads", "refs/remotes"], in: repo)) ?? ""
        var names: [String] = []
        for ref in list.split(separator: "\n").compactMap({ Self.ref(String($0)) }) {
            let name = ref.kind == .remote ? ref.name.split(separator: "/", maxSplits: 1).last.map(String.init) ?? ref.name : ref.name
            if !names.contains(name) { names.append(name) }
        }
        let mains = WorktreeInspector.baseRefs(ofRepo: repo).map { $0.hasPrefix("origin/") ? String($0.dropFirst(7)) : $0 }
        return names.first(where: mains.contains).map { [$0] } ?? names
    }

    /// "added TAB removed TAB path", or for a rename an empty path followed by the old and the new one.
    static func parse(numstat: String) -> [CommitDetails.File] {
        var files: [CommitDetails.File] = []
        var entries = numstat.split(separator: "\0", omittingEmptySubsequences: true).map(String.init).makeIterator()
        while let entry = entries.next() {
            let parts = entry.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 3 else { continue }
            var file = CommitDetails.File(path: parts[2], added: Int(parts[0].trimmed), removed: Int(parts[1]))
            if file.path.isEmpty {
                guard let old = entries.next(), let new = entries.next() else { break }
                file.path = new
                file.oldPath = old
            }
            files.append(file)
        }
        return files
    }

    /// What changed in one file. Empty when there is nothing to show as text.
    public static func diff(of file: CommitDetails.File, commit: String, in repo: URL) -> [DiffLine]? {
        // Literal, because a name such as "[id].tsx" would otherwise be read as a pattern.
        let paths = [file.oldPath, file.path].compactMap { $0 }.map { ":(top,literal)" + $0 }
        let arguments = ["show", "--first-parent", "--format=", "--patch", "-M", "--no-ext-diff", "--no-textconv", commit, "--"]
        return (try? git(arguments + paths, in: repo)).map(parse(diff:))
    }

    static func parse(diff: String) -> [DiffLine] {
        // Everything before the first "@@" names the file again.
        let lines = diff.split(separator: "\n", omittingEmptySubsequences: false).drop { !$0.hasPrefix("@@") }
        var result: [DiffLine] = lines.compactMap { line in
            switch line.first {
            case "+": DiffLine(kind: .added, text: String(line.dropFirst()))
            case "-": DiffLine(kind: .removed, text: String(line.dropFirst()))
            case " ": DiffLine(kind: .same, text: String(line.dropFirst()))
            case "@": DiffLine(kind: .gap, text: "")
            default: nil
            }
        }
        if result.first?.kind == .gap { result.removeFirst() }
        return result
    }

    // MARK: Its page on the web

    private static func page(of hash: String, in repo: URL) -> URL? {
        guard let remote = try? git(["remote", "get-url", "origin"], in: repo).trimmed,
              let known = try? git(["for-each-ref", "--count=1", "--contains", hash, "refs/remotes/origin"], in: repo), !known.isEmpty
        else { return nil }
        return WebPage(remote: remote)?.commit(hash)
    }
}
