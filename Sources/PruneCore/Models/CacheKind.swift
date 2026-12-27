import Foundation

/// The only folders Prune may ever clean. Each is refilled by the tool that owns it.
/// Actions take this type and not a path, so nothing else can be passed in.
public enum CacheKind: String, CaseIterable, Sendable {
    case apps, gradle, pnpm, npm, go

    public var name: String {
        switch self {
        case .apps: tr("App caches", "Cache app")
        case .gradle: "Gradle"
        case .pnpm: "pnpm"
        case .npm: "npm"
        case .go: "Go"
        }
    }

    public var path: String {
        switch self {
        case .apps: "Library/Caches"
        case .gradle: ".gradle/caches"
        case .pnpm: "Library/pnpm/store"
        case .npm: ".npm/_cacache"
        case .go: "Library/Caches/go-build"
        }
    }

    /// What may be removed right now. `openApps` holds lowercased names of apps that are running.
    func contents(home: URL, openApps: Set<String>, processes: [RunningProcess]) -> [URL] {
        let folder = home.appendingPathComponent(path)
        let isLink = (try? folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) ?? true
        // A Gradle daemon works from ~/.gradle/daemon and breaks when its cache disappears.
        let gradle = home.appendingPathComponent(".gradle").resolvingSymlinksInPath().path
        let busy = switch self {
        case .gradle: processes.contains { URL(fileURLWithPath: $0.folder).resolvingSymlinksInPath().path.hasPrefix(gradle + "/") }
        // A build reads back what it just put there.
        case .go: processes.contains { $0.name == "go" }
        case .apps, .pnpm, .npm: false
        }
        guard !isLink, !busy,
              let children = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        else { return [] }
        if self == .go { return children.filter { Self.isGoCache($0.lastPathComponent) } }
        guard self == .apps else { return children }
        return children.filter { child in
            let name = child.lastPathComponent.lowercased()
            return !Self.systemCaches.contains(name) && name != "go-build" && !OffLimits.contains(child) && !name.hasPrefix(".")
                && !openApps.contains { name == $0 || name.hasPrefix($0 + ".") }
        }
    }

    /// The same folders as `go clean -cache`: "00" to "ff". What stays is `fuzz`, with inputs that took hours to find.
    private static func isGoCache(_ name: String) -> Bool { name.count == 2 && name.allSatisfy { "0123456789abcdef".contains($0) } }

    /// macOS services keep these open and do not expect them to vanish.
    private static let systemCaches: Set<String> = ["cloudkit", "geoservices", "familycircle", "passkit", "gamekit"]
}
