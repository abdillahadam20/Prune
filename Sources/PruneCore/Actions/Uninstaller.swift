import Foundation

/// Call it only from the Plan, after the user confirmed.
public enum Uninstaller {
    /// Moves the app and its files to the Trash; nothing is deleted for good.
    public static func uninstall(_ app: InstalledApp, home: URL = FileManager.default.homeDirectoryForCurrentUser,
                                 folders: [URL]? = nil,
                                 trash: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) -> ActionOutcome {
        // Look again: the app may have been opened, replaced or removed since the scan.
        let now = InstalledAppScanner.find(home: home, folders: folders ?? InstalledAppScanner.folders(home: home))
        guard let current = now.first(where: { $0.url == app.url && $0.bundleID == app.bundleID }) else {
            return .skipped("sudah tidak ada")
        }
        guard current.blocker == nil else { return .skipped(current.blocker == .running ? "masih berjalan" : "tidak bisa dihapus Prune") }

        var moved = FolderSize.measure(app.url)
        do { try trash(app.url) } catch { return .failed("macOS tidak mengizinkan, app tidak diubah") }

        // Only what the user saw in the list, and only if it still belongs to this app alone.
        var kept = 0
        for file in current.leftovers where app.leftovers.contains(file) {
            let size = FolderSize.measure(file)
            do {
                try trash(file)
                moved = moved + size
            } catch { kept += 1 }
        }
        return .done(freed: moved.freeable, note: kept > 0 ? "\(kept) sisa file tertinggal" : nil)
    }
}
