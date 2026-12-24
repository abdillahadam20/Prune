import Foundation

/// Call it only from the Plan, after the user confirmed.
public enum Uninstaller {
    /// Moves the app and its files to the Trash. An app from Homebrew is deleted by Homebrew, and only its files go to the Trash.
    public static func uninstall(_ app: InstalledApp, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                 folders: [URL]? = nil, casks: [String: HomebrewCask]? = nil,
                                 trash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) },
                                 brew: ((HomebrewCask) -> Bool)? = nil) -> ActionOutcome {
        // Look again: the app may have been opened, replaced or removed since the scan.
        let now = InstalledAppScanner.find(home: home, folders: folders ?? InstalledAppScanner.folders(home: home), casks: casks ?? InstalledAppScanner.homebrewCasks())
        guard let current = now.first(where: { $0.url == app.url && $0.bundleID == app.bundleID }) else {
            return .skipped(.alreadyGone)
        }
        guard current.blocker == nil else { return .skipped(current.blocker == .running ? .stillRunning : .offLimits) }
        // The question said whether the app can be put back.
        guard current.cask == app.cask else { return .skipped(.changedSinceScan) }

        var moved = FolderSize.measure(app.url)
        var isUnfinished = false
        if let cask = current.cask {
            isUnfinished = !(brew?(cask) ?? cask.uninstall())
            // Homebrew puts the app back when it cannot finish, and then its files stay too.
            guard !InstalledAppScanner.exists(app.url) else { return .failed(.homebrewRefused(command: cask.command)) }
        } else {
            do { try trash(app.url) } catch { return .failed(.notPermitted) }
        }

        // Only what the user saw in the list, and only if it still belongs to this app alone.
        var kept = 0
        for file in current.leftovers where app.leftovers.contains(file) {
            let size = FolderSize.measure(file)
            do {
                try trash(file)
                // For an app from Homebrew only what is gone for good counts.
                if current.cask == nil { moved = moved + size }
            } catch { kept += 1 }
        }
        if isUnfinished, let cask = current.cask { return .done(freed: moved.freeable, note: .homebrewUnfinished(command: cask.command)) }
        return .done(freed: moved.freeable, note: kept > 0 ? .leftoversKept(kept) : nil)
    }
}
