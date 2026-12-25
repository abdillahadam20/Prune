import Foundation

/// What belongs to macOS and its own media apps. Reading inside makes macOS ask the user for access to Apple Music,
/// Photos and the like, so every scan checks here first, by name alone, and never touches the path.
enum OffLimits {
    /// Lowercase, for Library/Application Support and Library/Caches. Every com.apple name is off limits as well.
    private static let names: Set<String> = [
        "music", "itunes", "tv", "podcasts", "addressbook", "callhistorydb", "callhistorytransactions", "mobilesync",
    ]
    private static let guardedFolders = ["/library/application support", "/library/caches"]
    /// Media libraries that look like one file in Finder. They can lie anywhere, also on another disk.
    private static let packages = [".photoslibrary", ".photolibrary", ".migratedphotolibrary", ".aplibrary", ".musiclibrary", ".tvlibrary"]

    static func contains(_ url: URL) -> Bool { contains(path: url.path) }

    static func contains(path: String) -> Bool {
        guard let slash = path.utf8.lastIndex(of: UInt8(ascii: "/")) else { return false }
        let name = path[path.index(after: slash)...].lowercased()
        if packages.contains(where: name.hasSuffix) { return true }
        guard names.contains(name) || name == "com.apple" || name.hasPrefix("com.apple.") else { return false }
        let parent = path[..<slash].lowercased()
        // Xcode keeps whole copies of iOS in here, with folders of the same names. Those are the developer's own.
        return guardedFolders.contains(where: parent.hasSuffix) && !parent.contains("/library/developer/")
    }

    /// The media folders of the home folder itself. A folder called Music anywhere else is the user's own.
    static func isMediaFolder(_ url: URL, home: URL) -> Bool {
        ["music", "movies", "pictures"].contains(url.lastPathComponent.lowercased())
            && url.deletingLastPathComponent().standardizedFileURL.path == home.standardizedFileURL.path
    }

    /// Folders every Mac has. What lies in most of them is the user's own, but they themselves stay.
    private static let homeFolders: Set<String> = [
        "desktop", "documents", "downloads", "library", "movies", "music", "pictures", "public", "applications",
    ]
    private static let systemPlaces = ["/System", "/Library", "/Applications", "/usr", "/bin", "/sbin", "/opt", "/cores", "/private/etc", "/private/var/db"]

    /// Everything in here belongs to macOS or to apps. Apps go through Uninstall.
    static func isSystemPlace(_ folder: URL, home: URL) -> Bool {
        let path = folder.resolvingSymlinksInPath().path
        let home = home.resolvingSymlinksInPath().path
        return path == "/" || path == "/Volumes" || path == "/Users"
            || (systemPlaces + [home + "/Library", home + "/Applications"]).contains { path == $0 || path.hasPrefix($0 + "/") }
    }

    /// Must stay itself, also when what lies in it may go.
    static func isProtected(_ url: URL, home: URL) -> Bool {
        let path = url.resolvingSymlinksInPath().path
        let home = home.resolvingSymlinksInPath().path
        if isSystemPlace(url, home: URL(fileURLWithPath: home)) || home == path || home.hasPrefix(path + "/") { return true }
        return url.deletingLastPathComponent().resolvingSymlinksInPath().path == home && homeFolders.contains(url.lastPathComponent.lowercased())
    }
}
