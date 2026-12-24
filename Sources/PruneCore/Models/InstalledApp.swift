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

    /// Homebrew deletes the app for good, so only its files can be put back.
    public var isDeletedByHomebrew: Bool { cask != nil && !asksPassword }

    public var bytes: Int64 { appBytes + leftoverBytes }

    /// No sign of use for three months. Without any date nothing is claimed.
    public func isRare(now: Date = Date()) -> Bool {
        guard !isRunning, let lastSign else { return false }
        return now.timeIntervalSince(lastSign) > Self.rareAfter
    }
}
