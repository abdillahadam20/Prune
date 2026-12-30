import Foundation

/// Call it only from the Plan, after the user confirmed.
public enum Uninstaller {
    /// Quits the app first when it was open in the list, which the question then named.
    public static func quitAndUninstall(_ app: InstalledApp) async -> ActionOutcome {
        if app.isRunning, let obstacle = await AppQuitter.quitAll(of: app.url) { return .skipped(obstacle) }
        return uninstall(app)
    }

    /// Moves the app and its files to the Trash. An app from Homebrew is deleted by Homebrew, and only its files go to the Trash.
    /// Where it takes a password, Finder does the moving.
    public static func uninstall(_ app: InstalledApp, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                 folders: [URL]? = nil, casks: [String: HomebrewCask]? = nil,
                                 trash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) },
                                 finder: ((URL) -> Finder.Answer)? = nil, brew: ((HomebrewCask) -> Bool)? = nil) -> ActionOutcome {
        // Look again: the app may have been opened, replaced or removed since the scan.
        let now = InstalledAppScanner.find(home: home, folders: folders ?? InstalledAppScanner.folders(home: home), casks: casks ?? InstalledAppScanner.homebrewCasks())
        guard let current = now.first(where: { $0.url == app.url && $0.bundleID == app.bundleID }) else {
            return .skipped(.alreadyGone)
        }
        guard !current.isRunning else { return .skipped(.stillRunning) }
        guard current.blocker == nil else { return .skipped(.offLimits) }
        // The question said whether the app can be put back.
        guard current.cask == app.cask, current.asksPassword == app.asksPassword else { return .skipped(.changedSinceScan) }

        var moved = FolderSize.measure(app.url)
        var isUnfinished = false
        if current.asksPassword {
            switch finder?(app.url) ?? Finder.trash(app.url) {
            case .moved: break
            case .cancelled: return .skipped(.cancelled)
            case .notAllowed: return .failed(.finderNotAllowed)
            case .failed: return .failed(.notPermitted)
            }
            guard !InstalledAppScanner.exists(app.url) else { return .failed(.notPermitted) }
            // The app is in the Trash. This only clears Homebrew's record of it.
            if let cask = current.cask { isUnfinished = !(brew?(cask) ?? cask.uninstall()) }
        } else if let cask = current.cask {
            isUnfinished = !(brew?(cask) ?? cask.uninstall())
            // Homebrew puts the app back when it cannot finish, and then its files stay too.
            guard !InstalledAppScanner.exists(app.url) else { return .failed(.homebrewRefused(command: cask.command)) }
        } else {
            do { try trash(app.url) } catch { return .failed(.notPermitted) }
        }

        // Only what the user saw in the list, and only if it still belongs to this app alone.
        var kept = 0
        for file in current.leftovers + current.possibleLeftovers where app.leftovers.contains(file) {
            // A program that runs from these would go on without its files.
            if current.possibleUsedBy != nil, current.possibleLeftovers.contains(file) { kept += 1; continue }
            let size = FolderSize.measure(file)
            do {
                try trash(file)
                // For an app from Homebrew only what is gone for good counts.
                if !current.isDeletedByHomebrew { moved = moved + size }
            } catch { kept += 1 }
        }
        if isUnfinished, let cask = current.cask { return .done(freed: moved.freeable, note: .homebrewUnfinished(command: cask.command)) }
        return .done(freed: moved.freeable, note: kept > 0 ? .leftoversKept(kept) : nil)
    }
}
