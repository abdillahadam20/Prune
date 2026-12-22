import Foundation

public enum WorktreeScanner {
    public static func worktrees(ofRepo repo: URL) throws -> [Worktree] {
        parse(porcelain: try Shell.git(["worktree", "list", "--porcelain"], in: repo))
    }

    public static func parse(porcelain: String) -> [Worktree] {
        porcelain
            .components(separatedBy: "\n\n")
            .compactMap { block -> (path: String, head: String, branch: String?, prunable: Bool, locked: Bool)? in
                var path: String?, head = "", branch: String?, prunable = false, locked = false
                for line in block.split(separator: "\n") {
                    if line.hasPrefix("worktree ") { path = String(line.dropFirst(9)) }
                    else if line.hasPrefix("HEAD ") { head = String(line.dropFirst(5)) }
                    else if line.hasPrefix("branch ") {
                        branch = String(line.dropFirst(7)).replacingOccurrences(of: "refs/heads/", with: "")
                    }
                    else if line == "prunable" || line.hasPrefix("prunable ") { prunable = true }
                    else if line == "locked" || line.hasPrefix("locked ") { locked = true }
                }
                return path.map { ($0, head, branch, prunable, locked) }
            }
            .enumerated()
            .map { Worktree(path: $1.path, head: $1.head, branch: $1.branch, isMain: $0 == 0, isPrunable: $1.prunable, isLocked: $1.locked) }
    }
}
