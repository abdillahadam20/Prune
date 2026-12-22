import Foundation

/// The only folders Prune may ever clean. Each is refilled by the tool that owns it.
/// Actions take this type and not a path, so nothing else can be passed in.
public enum CacheKind: String, CaseIterable, Sendable {
    case apps, gradle, pnpm, npm

    public var name: String {
        switch self {
        case .apps: tr("App caches", "Cache app")
        case .gradle: "Gradle"
        case .pnpm: "pnpm"
        case .npm: "npm"
        }
    }

    public var path: String {
        switch self {
        case .apps: "Library/Caches"
        case .gradle: ".gradle/caches"
        case .pnpm: "Library/pnpm/store"
        case .npm: ".npm/_cacache"
        }
    }

    /// What may be removed right now. `openApps` holds lowercased names of apps that are running.
    func contents(home: URL, openApps: Set<String>, processes: [RunningProcess]) -> [URL] {
        let folder = home.appendingPathComponent(path)
        let isLink = (try? folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? true
        // A Gradle daemon works from ~/.gradle/daemon and breaks when its cache disappears.
        let gradle = home.appendingPathComponent(".gradle").resolvingSymlinksInPath().path
        let busy = self == .gradle && processes.contains {
            URL(fileURLWithPath: $0.folder).resolvingSymlinksInPath().path.hasPrefix(gradle + "/")
        }
        guard !isLink, !busy,
              let children = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return [] }
        guard self == .apps else { return children }
        return children.filter { child in
            let name = child.lastPathComponent.lowercased()
            return !Self.systemCaches.contains(name) && !name.hasPrefix("com.apple.") && !name.hasPrefix(".")
                && !openApps.contains { name == $0 || name.hasPrefix($0 + ".") }
        }
    }

    /// macOS services keep these open and do not expect them to vanish.
    private static let systemCaches: Set<String> = ["cloudkit", "geoservices", "familycircle", "passkit", "gamekit"]
}
