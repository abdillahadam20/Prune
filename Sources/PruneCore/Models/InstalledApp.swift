import Foundation

/// An app in an Applications folder, with the files it keeps in the user's Library.
public struct InstalledApp: Equatable, Sendable {
    /// What the last-use date is based on. macOS records openings for only some apps.
    public enum Evidence: Sendable {
        case opened, dataChanged, installed
    }

    /// Why Prune will not uninstall it.
    public enum Blocker: Equatable, Sendable {
        /// Homebrew needs a password for its own parts, or would remove more than this app.
        case homebrew(HomebrewCask)
        /// macOS asks for "App Management" before one app may change another.
        case needsPermission
    }

    public static let rareAfter: TimeInterval = 90 * 24 * 3600

    public var url: URL
    public var bundleID: String
    public var name: String
    public var lastSign: Date?
    public var evidence: Evidence?
    public var leftovers: [URL]
    public var appBytes: Int64
    public var leftoverBytes: Int64
    public var blocker: Blocker?
    /// Set when Homebrew installed it.
    public var cask: HomebrewCask?
    /// It has to quit first.
    public var isRunning = false
    /// Finder has to move it, and macOS asks for the Mac's password.
    public var asksPassword = false
    /// When it came into its folder. An update that replaces the whole app counts as well.
    public var installedAt: Date?
    /// What each of `leftovers` and `possibleLeftovers` takes. Empty until measured.
    public var leftoverSizes: [URL: Int64] = [:]
    /// Files outside Library with a name like the app's. They may belong to a tool of the same name,
    /// so they are not part of `leftovers` or the size until the user ticks them.
    public var possibleLeftovers: [URL] = []
    /// A program that runs from `possibleLeftovers`. They stay while it does.
    public var possibleUsedBy: String?

    /// Homebrew deletes the app for good, so only its files can be put back.
    public var isDeletedByHomebrew: Bool { cask != nil && !asksPassword }

    public var bytes: Int64 { appBytes + leftoverBytes }

    /// The same app, but uninstalling it leaves these files where they are.
    public func keeping(_ kept: Set<URL>) -> InstalledApp {
        var app = self
        app.leftovers.removeAll(where: kept.contains)
        app.leftoverBytes = max(leftoverBytes - leftovers.filter(kept.contains).reduce(0) { $0 + (leftoverSizes[$1] ?? 0) }, 0)
        return app
    }

    /// The same app, but uninstalling it also takes these of its `possibleLeftovers`.
    public func adding(_ ticked: Set<URL>) -> InstalledApp {
        var app = self
        let added = possibleLeftovers.filter(ticked.contains)
        app.possibleLeftovers.removeAll(where: ticked.contains)
        app.leftovers += added
        app.leftoverBytes += added.reduce(0) { $0 + (leftoverSizes[$1] ?? 0) }
        return app
    }

    /// No sign of use for three months. Without any date nothing is claimed.
    public func isRare(now: Date = Date()) -> Bool {
        guard !isRunning, let lastSign else { return false }
        return now.timeIntervalSince(lastSign) > Self.rareAfter
    }
}

public enum InstalledAppOrder: CaseIterable, Sendable {
    /// Biggest first, or newest first.
    case size, name, installed

    public func sorted(_ apps: [InstalledApp]) -> [InstalledApp] {
        let byName = { (a: InstalledApp, b: InstalledApp) in a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending }
        return switch self {
        case .size: apps.sorted { $0.bytes == $1.bytes ? byName($0, $1) : $0.bytes > $1.bytes }
        case .name: apps.sorted(by: byName)
        // Without a date it goes last.
        case .installed: apps.sorted { a, b in
            let (first, second) = (a.installedAt ?? .distantPast, b.installedAt ?? .distantPast)
            return first == second ? byName(a, b) : first > second
        }
        }
    }
}
