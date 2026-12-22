import Foundation

/// Reads a project's branches from the copy on this Mac, and turns what the user typed into a name git accepts.
public enum BranchScanner {
    /// Newest first. Nil when git cannot read the project. Never goes online.
    public static func branches(in folder: URL) -> [Branch]? {
        // The worktree path is where a branch is open, which git will not let a second one use.
        let format = "--format=%(refname)%1f%(worktreepath)%1f%(committerdate:unix)%1f%(symref)"
        let list = ["for-each-ref", "--sort=-committerdate", format, "refs/heads", "refs/remotes"]
        guard let refs = try? Shell.git(list, in: folder), let remotes = try? Shell.git(["remote"], in: folder) else { return nil }
        return parse(refs: refs, remotes: remotes.split(separator: "\n").map(String.init).map { $0.trimmed }.filter { !$0.isEmpty })
    }

    static func parse(refs: String, remotes: [String]) -> [Branch] {
        var locals: [String: Branch] = [:]
        var onServer: [String: Branch] = [:]
        for line in refs.split(separator: "\n") {
            let parts = line.split(separator: "\u{1f}", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            // A symref is another name for a branch, such as origin/HEAD, and not one of its own.
            guard parts.count == 4, parts[3].isEmpty, let seconds = TimeInterval(parts[2]) else { continue }
            let ref = parts[0], worktree = parts[1].isEmpty ? nil : parts[1], date = Date(timeIntervalSince1970: seconds)
            if ref.hasPrefix("refs/heads/") {
                let name = String(ref.dropFirst("refs/heads/".count))
                locals[name] = Branch(name: name, remote: nil, folder: worktree, date: date)
            } else if ref.hasPrefix("refs/remotes/") {
                // A remote name may hold a slash too, so match a known one whole instead of cutting at the first.
                guard let remote = remotes.filter({ ref.hasPrefix("refs/remotes/\($0)/") }).max(by: { $0.count < $1.count }) else { continue }
                let name = String(ref.dropFirst("refs/remotes/\(remote)/".count))
                // Several remotes may have it; origin is the one the user's git app shows.
                if let seen = onServer[name], seen.remote == "origin" || remote != "origin" { continue }
                onServer[name] = Branch(name: name, remote: remote, folder: worktree, date: date)
            }
        }
        // Switching to the local twin is the better offer: it is the one that gets pushed.
        let server = onServer.values.filter { locals[$0.name] == nil }
        // Branches that share a commit would otherwise swap places between reads.
        return (Array(locals.values) + server).sorted { $0.date == $1.date ? $0.name < $1.name : $0.date > $1.date }
    }

    /// What the user typed, as a name git accepts: "Fix the total" becomes "fix-the-total". Empty when nothing usable is left.
    public static func name(from text: String) -> String {
        let spaced = text.trimmed.lowercased().replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
        let allowed = spaced.filter { $0.isLetter || $0.isNumber || "-_./".contains($0) }
        var folded = allowed
        // A run of the same mark reads as a typo, and git refuses some of them outright.
        for (run, mark) in [("-+", "-"), ("/+", "/"), ("\\.+", ".")] {
            folded = folded.replacingOccurrences(of: run, with: mark, options: .regularExpression)
        }
        return folded.trimmingCharacters(in: CharacterSet(charactersIn: "-./"))
    }
}
