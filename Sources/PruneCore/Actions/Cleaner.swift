import Foundation

/// Everything here deletes for good. Call it only from the Plan, after the user confirmed.
public enum Cleaner {
    /// Looks at the worktree again first: the scan the user saw may be minutes old.
    public static func removeWorktree(_ item: WorkItem) -> ActionOutcome {
        let path = item.worktree.path
        guard var now = WorkScanner.inspect(repo: item.repo).first(where: { $0.worktree.path == path }) else {
            return .skipped(.alreadyGone)
        }
        // Counts only while the last commit is still the one GitHub merged.
        now.pullRequest = item.pullRequest
        guard !now.worktree.isMain, now.category() == .done, now.state == item.state,
              now.worktree.head == item.worktree.head, now.worktree.branch == item.worktree.branch
        else { return .skipped(.changedSinceScan) }

        let size = FolderSize.measure(URL(fileURLWithPath: path)).freeable
        do {
            // Never --force: git itself refuses when something is unsaved or locked.
            _ = try Shell.git(["worktree", "remove", "--", path], in: item.repo)
        } catch {
            return .failed(.gitRefused)
        }
        // Git holds no proof of a squash merge, so the branch stays as a safety net.
        if now.isMergedOnGitHub { return .done(freed: size, note: .branchKept) }
        guard case .merged = now.state, let branch = now.worktree.branch else { return .done(freed: size, note: nil) }
        // -d, not -D: git keeps the branch when it is not sure everything is merged.
        let deleted = Shell.gitSucceeds(["branch", "-d", "--", branch], in: item.repo)
        return .done(freed: size, note: deleted ? nil : .branchKept)
    }

    public static func clean(_ kind: CacheKind, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                             openApps: Set<String>) -> ActionOutcome {
        let contents = kind.contents(home: home, openApps: openApps, processes: ProcessScanner.all())
        guard !contents.isEmpty else { return .skipped(.inUseOrEmpty) }
        var freed: Int64 = 0
        var kept = 0
        for url in contents {
            let before = FolderSize.measure(url).freeable
            do {
                try FileManager.default.removeItem(at: url)
                freed += before
            } catch {
                kept += 1
                freed += max(before - FolderSize.measure(url).freeable, 0)
            }
        }
        if freed == 0, kept > 0 { return .failed(.notPermitted) }
        return .done(freed: freed, note: kept > 0 ? .foldersKept(kept) : nil)
    }
}
