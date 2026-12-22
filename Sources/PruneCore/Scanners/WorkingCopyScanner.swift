import Foundation

/// Reads one project folder for the Git screen. Changes nothing and never goes online.
public enum WorkingCopyScanner {
    public static func read(_ folder: URL) -> WorkingCopy? {
        // Without renames, both halves of one show up as a file each, and each can be ticked.
        let list = ["status", "--porcelain", "-z", "--untracked-files=all", "--no-renames"]
        guard let status = try? Shell.git(list, in: folder) else { return nil }
        let branch = text(["symbolic-ref", "--quiet", "--short", "HEAD"], folder)
        let remote = branch.flatMap { remoteName(of: $0, in: folder) }
        let main = WorktreeInspector.baseRefs(ofRepo: folder).first.map { $0.hasPrefix("origin/") ? String($0.dropFirst(7)) : $0 }
        var copy = WorkingCopy(folder: folder, branch: branch, head: text(["rev-parse", "--verify", "--quiet", "HEAD"], folder) ?? "",
                               files: files(from: status), isUnfinished: isUnfinished(folder), author: author(folder), remote: remote,
                               isPublished: false, ahead: 0, behind: 0, mainBranch: main)
        guard let branch, let remote, !copy.head.isEmpty else { return copy }
        // Compared with the branch of the same name, because that is where a push goes. The upstream may well be main.
        let twin = "refs/remotes/\(remote)/\(branch)"
        copy.isPublished = Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", twin], in: folder)
        copy.ahead = count(copy.isPublished ? ["HEAD", "^" + twin] : ["HEAD", "--not", "--remotes=\(remote)"], folder)
        copy.behind = copy.isPublished ? count([twin, "^HEAD"], folder) : 0
        if let main, main != branch, let address = text(["remote", "get-url", remote], folder) {
            copy.requestPage = WebPage(remote: address)?.newRequest(from: branch, into: main)
        }
        return copy
    }

    /// What a commit of this file would record: the file on disk against the last commit. Nil when it is too big to draw.
    public static func diff(of file: WorkDetails.ChangedFile, in folder: URL) -> [DiffLine]? {
        let size = (try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(file.path).path)[.size] as? Int) ?? 0
        guard size < 2_000_000 else { return nil }
        let options = ["-c", "color.ui=false", "--literal-pathspecs", "diff", "--no-ext-diff", "--no-textconv", "--no-renames"]
        let tracked = (try? Shell.git(options + ["HEAD", "--", file.path], in: folder)) ?? ""
        if !tracked.isEmpty { return HistoryScanner.parse(diff: tracked) }
        // Git does not know the file yet, so hold it against nothing. "Different" is exit status 1 here.
        let new = try? Shell.execute("/usr/bin/git", options + ["--no-index", "--", "/dev/null", file.path], in: folder, environment: Shell.gitEnvironment)
        return HistoryScanner.parse(diff: new?.stdout ?? "")
    }

    static func files(from status: String) -> [WorkDetails.ChangedFile] {
        var seen: Set<String> = []
        // A path that ends in a slash is another git project inside this one, which must not be committed.
        return WorkDetailsScanner.parse(status: status).filter { !$0.path.hasSuffix("/") && seen.insert($0.path).inserted }
    }

    /// The branch's own server, or "origin", or the only one there is.
    static func remoteName(of branch: String, in folder: URL) -> String? {
        let all = (text(["remote"], folder) ?? "").split(separator: "\n").map(String.init)
        if let own = text(["config", "--get", "branch.\(branch).remote"], folder), all.contains(own) { return own }
        return all.contains("origin") ? "origin" : all.count == 1 ? all[0] : nil
    }

    private static func isUnfinished(_ folder: URL) -> Bool {
        ["MERGE_HEAD", "CHERRY_PICK_HEAD", "REVERT_HEAD", "rebase-merge", "rebase-apply"].contains { name in
            guard let path = text(["rev-parse", "--git-path", name], folder) else { return false }
            return FileManager.default.fileExists(atPath: URL(fileURLWithPath: path, relativeTo: folder).path)
        }
    }

    private static func author(_ folder: URL) -> String? {
        // "Name <email> 1700000000 +0700"
        guard let line = text(["-c", "user.useConfigOnly=true", "var", "GIT_AUTHOR_IDENT"], folder), let end = line.lastIndex(of: ">") else { return nil }
        return String(line[...end])
    }

    private static func count(_ range: [String], _ folder: URL) -> Int {
        text(["rev-list", "--count"] + range + ["--"], folder).flatMap(Int.init) ?? 0
    }

    private static func text(_ arguments: [String], _ folder: URL) -> String? {
        guard let output = try? Shell.git(arguments, in: folder).trimmed, !output.isEmpty else { return nil }
        return output
    }
}
