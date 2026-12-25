import Foundation

/// Removes work that is not finished, because the user picked it by hand.
/// Call it only from the Plan, after the user confirmed.
public enum Remover {
    public typealias Move = (URL) throws -> Void

    public enum Way: Sendable {
        case trash, permanent

        var move: Move {
            switch self {
            case .trash: { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }
            case .permanent: { try FileManager.default.removeItem(at: $0) }
            }
        }
    }

    /// The branch always stays, so commits on it are never lost.
    public static func remove(_ item: WorkItem, _ way: Way, move: Move? = nil) -> ActionOutcome {
        let folder = URL(fileURLWithPath: item.worktree.path)
        guard let now = WorkScanner.inspect(repo: item.repo).first(where: { $0.worktree.path == item.worktree.path }),
              now.state != .missing else { return .skipped(.alreadyGone) }
        guard now.runningProgram == nil else { return .skipped(.programRunning) }
        guard now.canBeRemoved else { return .skipped(.offLimits) }
        // The question named what would be lost, so nothing may have been added since.
        guard now.worktree.head == item.worktree.head, now.worktree.branch == item.worktree.branch,
              now.uncommittedFiles == item.uncommittedFiles, now.localOnlyFiles == item.localOnlyFiles
        else { return .skipped(.changedSinceScan) }

        let outcome = remove([folder], move ?? way.move)
        // In the Trash git's record stays, so putting the folder back makes it work again.
        if case .done(let freed, nil) = outcome {
            if way == .permanent { _ = Shell.gitSucceeds(["worktree", "remove", "--", item.worktree.path], in: item.repo) }
            return .done(freed: freed, note: now.worktree.branch == nil ? nil : .branchKept)
        }
        return outcome
    }

    public static func remove(_ folder: FolderWork, _ way: Way, move: Move? = nil) -> ActionOutcome {
        guard FileManager.default.fileExists(atPath: folder.url.path) else { return .skipped(.alreadyGone) }
        guard let now = FolderScanner.again(folder) else { return .skipped(.changedSinceScan) }
        guard now.latest == folder.latest, now.bytes == folder.bytes else { return .skipped(.changedSinceScan) }
        if folder.isLoose { return remove(FolderScanner.looseFiles(in: folder.url), move ?? way.move) }
        // A git project holds its whole history. It is never part of a plain folder in the list.
        guard RepoFinder.repos(under: folder.url).isEmpty else { return .skipped(.offLimits) }
        guard ProcessScanner.main(in: folder.url.path, among: ProcessScanner.all()) == nil else { return .skipped(.programRunning) }
        return remove([folder.url], move ?? way.move)
    }

    /// A single file or folder the user ticked while looking through a folder.
    public static func remove(_ entry: FolderEntry, _ way: Way, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                              move: Move? = nil) -> ActionOutcome {
        guard FileManager.default.fileExists(atPath: entry.url.path) else { return .skipped(.alreadyGone) }
        guard let now = FolderContentsScanner.again(entry, home: home) else { return .skipped(.changedSinceScan) }
        guard now.blocker == nil else { return .skipped(.offLimits) }
        guard now.kind == entry.kind, now.bytes == entry.bytes, now.changedAt == entry.changedAt, now.fileCount == entry.fileCount
        else { return .skipped(.changedSinceScan) }
        // It was offered because the other one stays, so that one must still be there.
        if let twin = entry.twin, !FolderContentsScanner.areTwins(entry.url, twin) { return .skipped(.twinGone) }
        if entry.kind == .folder, ProcessScanner.main(in: entry.url.path, among: ProcessScanner.all()) != nil { return .skipped(.programRunning) }
        return remove([entry.url], move ?? way.move)
    }

    private static func remove(_ urls: [URL], _ move: Move) -> ActionOutcome {
        var freed: Int64 = 0
        var kept = 0
        for url in urls {
            let before = FolderSize.measure(url).freeable
            do {
                try move(url)
                freed += before
            } catch {
                kept += 1
                freed += max(before - FolderSize.measure(url).freeable, 0)
            }
        }
        if freed == 0, kept > 0 { return .failed(.notPermitted) }
        return .done(freed: freed, note: kept > 0 ? .leftoversKept(kept) : nil)
    }
}
