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

    /// Every branch, newest first. Nil when git cannot read the project.
    public static func commits(in repo: URL, limit: Int) -> [Commit]? {
        let format = "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%D%x1f%s"
        let everything = ["log", "--date-order", "--decorate=full", "--max-count=\(limit)", format, "--branches", "--remotes", "--tags"]
        // A new project has no HEAD yet, and asking for it would fail.
        let hasHead = Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", "HEAD"], in: repo)
        return (try? git(everything + (hasHead ? ["HEAD"] : []) + ["--"], in: repo)).map(parse(log:))
    }

    static func parse(log: String) -> [Commit] {
        log.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\u{1f}", maxSplits: 5, omittingEmptySubsequences: false).map(String.init)
            guard parts.count == 6, let seconds = TimeInterval(parts[2]) else { return nil }
            return Commit(hash: parts[0], parents: parts[1].split(separator: " ").map(String.init), author: parts[3],
                          date: Date(timeIntervalSince1970: seconds), subject: parts[5],
                          refs: parts[4].components(separatedBy: ", ").compactMap(ref))
        }
    }

    private static func ref(_ text: String) -> Commit.Ref? {
        let name = text.replacingOccurrences(of: "HEAD -> ", with: "").replacingOccurrences(of: "tag: ", with: "")
        if name.hasPrefix("refs/heads/") { return .init(name: String(name.dropFirst(11)), kind: .branch) }
        if name.hasPrefix("refs/tags/") { return .init(name: String(name.dropFirst(10)), kind: .tag) }
        if name.hasPrefix("refs/remotes/"), !name.hasSuffix("/HEAD") { return .init(name: String(name.dropFirst(13)), kind: .remote) }
        return nil
    }

    // MARK: One commit

    public static func details(of hash: String, in repo: URL) -> CommitDetails? {
        guard let text = try? git(["show", "-s", "--format=%H%x1f%P%x1f%ct%x1f%an%x1f%s%x1f%b", hash, "--"], in: repo) else { return nil }
        let parts = text.split(separator: "\u{1f}", maxSplits: 5, omittingEmptySubsequences: false).map(String.init)
        guard parts.count == 6, let seconds = TimeInterval(parts[2]) else { return nil }
        let files = (try? git(["show", "--first-parent", "--format=", "--numstat", "-z", "-M", "--no-ext-diff", "--no-textconv", hash, "--"], in: repo)) ?? ""
        return CommitDetails(hash: parts[0], author: parts[3], date: Date(timeIntervalSince1970: seconds), subject: parts[4],
                             body: parts[5].trimmed, isMerge: parts[1].contains(" "), files: parse(numstat: files),
                             page: page(of: hash, in: repo))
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
