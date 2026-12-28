import Foundation

public enum WorktreeScanner {
    /// Only folders that belong to this project. Its list is a file that someone else may have written, and can name any folder on the Mac.
    public static func worktrees(ofRepo repo: URL) throws -> [Worktree] {
        let found: [Worktree]
        // Ended by a zero, because a path can hold a new line and so look like more than one entry. Git before 2.36 cannot do that.
        if let list = try? Shell.git(["worktree", "list", "--porcelain", "-z"], in: repo) {
            found = parse(porcelain: list, end: "\0")
        } else {
            found = parse(porcelain: try Shell.git(["worktree", "list", "--porcelain"], in: repo))
        }
        guard found.contains(where: { !$0.isMain }) else { return found }
        let records = records(of: repo)
        return found.filter { $0.isMain || !FileManager.default.fileExists(atPath: $0.path) || belongs($0.path, to: records) }
    }

    /// Where the project keeps its notes about each worktree.
    private static func records(of repo: URL) -> String? {
        guard let folder = try? Shell.git(["rev-parse", "--git-common-dir"], in: repo).trimmed, !folder.isEmpty else { return nil }
        return real(URL(fileURLWithPath: folder, relativeTo: repo).appendingPathComponent("worktrees"))
    }

    /// A worktree has a file named .git that leads back to the project's own note about it.
    private static func belongs(_ path: String, to records: String?) -> Bool {
        let folder = URL(fileURLWithPath: path, isDirectory: true)
        guard let records, let text = try? String(contentsOf: folder.appendingPathComponent(".git"), encoding: .utf8), text.hasPrefix("gitdir: "),
              let note = real(URL(fileURLWithPath: String(text.dropFirst("gitdir: ".count)).trimmed, relativeTo: folder)) else { return false }
        return URL(fileURLWithPath: note).deletingLastPathComponent().path == records
    }

    /// With every link followed. Nil when it is not there.
    private static func real(_ url: URL) -> String? {
        guard let path = realpath(url.path, nil) else { return nil }
        defer { free(path) }
        return String(cString: path)
    }

    public static func parse(porcelain: String, end: String = "\n") -> [Worktree] {
        porcelain
            .components(separatedBy: end + end)
            .compactMap { block -> (path: String, head: String, branch: String?, prunable: Bool, locked: Bool)? in
                var path: String?, head = "", branch: String?, prunable = false, locked = false
                for line in block.components(separatedBy: end) {
                    if line.hasPrefix("worktree ") { path = String(line.dropFirst(9)) }
                    else if line.hasPrefix("HEAD ") { head = String(line.dropFirst(5)) }
                    else if line.hasPrefix("branch ") {
                        branch = String(line.dropFirst(7)).replacingOccurrences(of: "refs/heads/", with: "")
                    }
                    else if line == "prunable" || line.hasPrefix("prunable ") { prunable = true }
                    else if line == "locked" || line.hasPrefix("locked ") { locked = true }
                }
                // It goes to git again later, and there anything else could be an option.
                guard head.isEmpty || [40, 64].contains(head.count) && head.allSatisfy(\.isHexDigit) else { return nil }
                return path.map { ($0, head, branch, prunable, locked) }
            }
            .enumerated()
            .map { Worktree(path: $1.path, head: $1.head, branch: $1.branch, isMain: $0 == 0, isPrunable: $1.prunable, isLocked: $1.locked) }
    }
}
