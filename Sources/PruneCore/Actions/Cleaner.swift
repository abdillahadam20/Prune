import Foundation

public enum CleanOutcome: Equatable, Sendable {
    /// `note` tells what was kept on purpose, if anything.
    case done(freed: Int64, note: String?)
    /// The situation changed since the scan, so nothing was touched.
    case skipped(String)
    case failed(String)
}

/// Everything here deletes for good. Call it only from the Plan, after the user confirmed.
public enum Cleaner {
    /// Looks at the worktree again first: the scan the user saw may be minutes old.
    public static func removeWorktree(_ item: WorkItem) -> CleanOutcome {
        let path = item.worktree.path
        guard let now = WorkScanner.inspect(repo: item.repo).first(where: { $0.worktree.path == path }) else {
            return .skipped("sudah tidak ada")
        }
        guard !now.worktree.isMain, now.category() == .done, now.state == item.state,
              now.worktree.head == item.worktree.head, now.worktree.branch == item.worktree.branch
        else { return .skipped("berubah sejak dipindai") }

        let size = FolderSize.measure(URL(fileURLWithPath: path)).freeable
        do {
            // Never --force: git itself refuses when something is unsaved or locked.
            _ = try Shell.git(["worktree", "remove", "--", path], in: item.repo)
        } catch {
            return .failed("git menolak menghapusnya")
        }
        guard case .merged = now.state, let branch = now.worktree.branch else { return .done(freed: size, note: nil) }
        // -d, not -D: git keeps the branch when it is not sure everything is merged.
        let deleted = Shell.gitSucceeds(["branch", "-d", "--", branch], in: item.repo)
        return .done(freed: size, note: deleted ? nil : "branch disimpan")
    }

    public static func clean(_ kind: CacheKind, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                             openApps: Set<String>) -> CleanOutcome {
        let contents = kind.contents(home: home, openApps: openApps, processes: ProcessScanner.all())
        guard !contents.isEmpty else { return .skipped("sedang dipakai atau sudah kosong") }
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
        if freed == 0, kept > 0 { return .failed("macOS tidak mengizinkan") }
        return .done(freed: freed, note: kept > 0 ? "\(kept) folder dilewati" : nil)
    }
}
