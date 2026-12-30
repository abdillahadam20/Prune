import CoreServices
import Darwin
import Foundation

public enum InstalledAppScanner {
    public static func folders(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [URL] {
        [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
    }

    public static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser, folders: [URL]? = nil) async -> [InstalledApp] {
        let found = find(home: home, folders: folders ?? Self.folders(home: home))
        return await withTaskGroup(of: InstalledApp.self) { group in
            var waiting = found.makeIterator()
            for _ in 0..<4 { if let app = waiting.next() { group.addTask { measured(app) } } }
            var result: [InstalledApp] = []
            for await app in group {
                result.append(app)
                if let next = waiting.next() { group.addTask { measured(next) } }
            }
            return result.sorted { $0.bytes > $1.bytes }
        }
    }

    /// Everything except the sizes, so an app can be checked again quickly before it is removed.
    static func find(home: URL, folders: [URL], casks: [String: HomebrewCask] = homebrewCasks()) -> [InstalledApp] {
        let programs = ProcessScanner.pids().compactMap(ProcessScanner.path(of:))
        let bundles = folders.flatMap(appBundles(in:)).compactMap(identity(of:))
        let places = placesOutsideLibrary(home: home)
        return bundles.map { app in
            let cask = casks[app.url.resolvingSymlinksInPath().path]
            // Two copies share their files, so neither may take them along.
            let isShared = bundles.contains { $0.url != app.url && ($0.id == app.id || $0.name == app.name) }
            let inLibrary = isShared ? [] : leftovers(bundleID: app.id, name: app.name, home: home)
            let others = bundles.filter { $0.url != app.url }.map(\.names)
            let named = isShared ? [] : outsideLibrary(names: app.names, others: others, in: places)
            // A link into the app is dead without it. One into a file that may be the app's is as unsure as that file.
            let links = isShared ? [] : commandLinks(home: home)
            let deadLinks = links.filter { isInside($0.target, [app.url]) }.map(\.link)
            let possible = named + links.filter { isInside($0.target, named) }.map(\.link)
            let access = access(to: app.url)
            let sign = lastSign(of: app.url, leftovers: inLibrary)
            return InstalledApp(url: app.url, bundleID: app.id, name: app.name, lastSign: sign?.date, evidence: sign?.evidence,
                                leftovers: inLibrary + deadLinks, appBytes: 0, leftoverBytes: 0,
                                blocker: blocker(access: access, cask: cask), cask: cask,
                                isRunning: programs.contains { isRunning($0, of: app.url) }, asksPassword: access == .password,
                                installedAt: addedAt(app.url), possibleLeftovers: possible, possibleUsedBy: program(in: named, among: programs))
        }
    }

    private static func measured(_ app: InstalledApp) -> InstalledApp {
        var app = app
        app.appBytes = FolderSize.measure(app.url).freeable
        var files = FolderSize.zero
        for file in app.leftovers {
            let size = FolderSize.measure(file)
            app.leftoverSizes[file] = size.freeable
            files = files + size
        }
        app.leftoverBytes = files.freeable
        for file in app.possibleLeftovers { app.leftoverSizes[file] = FolderSize.measure(file).freeable }
        return app
    }

    // MARK: Finding apps

    private static func appBundles(in folder: URL) -> [URL] {
        children(of: folder).flatMap { url -> [URL] in
            guard !isLink(url) else { return [] }
            if url.pathExtension == "app" { return [url] }
            return url.hasDirectoryPath ? children(of: url).filter { $0.pathExtension == "app" && !isLink($0) } : []
        }
    }

    /// Nil for macOS's own apps, Prune, and bundles whose ID could point outside its own files.
    private static func identity(of url: URL) -> (url: URL, id: String, name: String, names: Set<String>)? {
        let plist = url.appendingPathComponent("Contents/Info.plist")
        guard let data = try? Data(contentsOf: plist),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let id = info["CFBundleIdentifier"] as? String, isSafeID(id),
              !id.lowercased().hasPrefix("com.apple."), id != Bundle.main.bundleIdentifier
        else { return nil }
        let name = url.deletingPathExtension().lastPathComponent
        return (url, id, name, namesOutsideLibrary(bundleID: id, name: name, program: info["CFBundleExecutable"] as? String))
    }

    // MARK: Leftovers

    static func isSafeID(_ id: String) -> Bool {
        id.wholeMatch(of: /[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)+/) != nil
    }

    /// Folders in Library that belong to macOS or hold things like iPhone backups, whatever an app is called.
    private static let reservedNames: Set<String> = [
        "apple", "addressbook", "callhistorydb", "clouddocs", "crashreporter", "diagnosticreports", "dock", "facetime",
        "fileprovider", "google", "icloud", "knowledge", "microsoft", "mobilesync", "mozilla", "adobe", "jetbrains", "synccenter",
    ]

    /// Only exact names, never "starts with", so another app's files cannot match.
    /// Sandbox containers are left out: macOS guards them and would ask for permission during a scan.
    static func leftovers(bundleID: String, name: String, home: URL) -> [URL] {
        guard isSafeID(bundleID) else { return [] }
        let library = home.appendingPathComponent("Library")
        var paths = [
            "Application Support/\(bundleID)", "Caches/\(bundleID)", "Caches/\(bundleID).ShipIt", "HTTPStorages/\(bundleID)",
            "HTTPStorages/\(bundleID).binarycookies", "Logs/\(bundleID)", "Preferences/\(bundleID).plist",
            "Saved Application State/\(bundleID).savedState", "WebKit/\(bundleID)",
        ]
        let isPlainName = name.count > 2 && !name.contains("/") && !name.hasPrefix(".") && !reservedNames.contains(name.lowercased())
        if isPlainName { paths += ["Application Support/\(name)", "Caches/\(name)", "Logs/\(name)"] }
        return paths.map { library.appendingPathComponent($0) }.filter { !OffLimits.contains($0) && exists($0) && !isLink($0) }
    }

    // MARK: Leftovers outside Library

    /// How an app may call its folders there: "Paint Pro" becomes "paint-pro".
    private static func namesOutsideLibrary(bundleID: String, name: String, program: String?) -> Set<String> {
        let names = [name, program ?? ""].map { $0.lowercased().replacingOccurrences(of: " ", with: "-") }
        return Set(names.filter { $0.count > 2 && !$0.hasPrefix(".") && !reservedNames.contains($0) } + [bundleID.lowercased()])
    }

    /// Everything in the folders where apps made like a terminal tool keep their files.
    private static func placesOutsideLibrary(home: URL) -> [URL] {
        [".config", ".local/share", ".local/state", ".cache", "Library/Preferences"].flatMap { place -> [URL] in
            let folder = home.appendingPathComponent(place)
            // Someone who keeps settings in a git project links this folder to it.
            guard isRealPlace(folder, home: home) else { return [] }
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            // Preferences also holds folders, which are not settings of one app.
            return names.filter { place != "Library/Preferences" || $0.hasSuffix(".plist") }.sorted()
                .map { folder.appendingPathComponent($0) }.filter { !isLink($0) }
        }
    }

    private static func isRealPlace(_ folder: URL, home: URL) -> Bool {
        let path = String(folder.path.dropFirst(home.path.count))
        return folder.resolvingSymlinksInPath().path == home.resolvingSymlinksInPath().path + path
    }

    /// "paint" and "paint-core" for Paint, unless another app fits as well or better.
    private static func outsideLibrary(names: Set<String>, others: [Set<String>], in places: [URL]) -> [URL] {
        places.filter { file in
            let isSetting = file.pathExtension == "plist"
            let name = (isSetting ? file.deletingPathExtension() : file).lastPathComponent.lowercased()
            // What has the app's ID in Preferences is certain, and already in `leftovers`.
            if isSetting, name.contains(".") { return false }
            let isExact = { (names: Set<String>) in names.contains(name) }
            let isPart = { (names: Set<String>) in names.contains { name.hasPrefix($0 + "-") } }
            if isExact(names) { return !others.contains(where: isExact) }
            return isPart(names) && !others.contains { isExact($0) || isPart($0) }
        }
    }

    /// Commands for the terminal, which many apps put in ~/.local/bin as a link.
    private static func commandLinks(home: URL) -> [(link: URL, target: URL)] {
        let folder = home.appendingPathComponent(".local/bin")
        guard isRealPlace(folder, home: home) else { return [] }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.sorted().map { folder.appendingPathComponent($0) }.filter(isLink).map { ($0, $0.resolvingSymlinksInPath()) }
    }

    private static func isInside(_ file: URL, _ folders: [URL]) -> Bool {
        let path = file.resolvingSymlinksInPath().path
        return folders.contains { path.hasPrefix($0.resolvingSymlinksInPath().path + "/") }
    }

    /// The name of a program that runs from one of these.
    private static func program(in folders: [URL], among programs: [String]) -> String? {
        programs.map { URL(fileURLWithPath: $0) }.first { isInside($0, folders) }?.lastPathComponent
    }

    // MARK: Last use

    private static func addedAt(_ app: URL) -> Date? {
        try? app.resourceValues(forKeys: [.addedToDirectoryDateKey]).addedToDirectoryDate
    }

    private static func lastSign(of app: URL, leftovers: [URL]) -> (date: Date, evidence: InstalledApp.Evidence)? {
        var signs: [(Date, InstalledApp.Evidence)] = []
        if let item = MDItemCreateWithURL(nil, app as CFURL), let date = MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date {
            signs.append((date, .opened))
        }
        // One level deep is enough: apps rewrite something near the top every time they run.
        let files = leftovers + leftovers.flatMap(children(of:))
        signs += files.compactMap { try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate }
            .map { ($0, .dataChanged) }
        if let added = addedAt(app) {
            signs.append((added, .installed))
        }
        return signs.filter { $0.0 <= Date() }.max { $0.0 < $1.0 }.map { (date: $0.0, evidence: $0.1) }
    }

    // MARK: Blockers

    private static func blocker(access: Access, cask: HomebrewCask?) -> InstalledApp.Blocker? {
        if let cask, !cask.isSimple { return .homebrew(cask) }
        return access == .permission ? .needsPermission : nil
    }

    /// macOS starts widgets and share buttons by itself, also for an app nobody opened, and there is no way to quit them.
    static func isRunning(_ program: String, of app: URL) -> Bool {
        [app.path, app.resolvingSymlinksInPath().path].contains { path in
            program.hasPrefix(path + "/")
                && !["PlugIns", "Extensions"].contains { program.hasPrefix("\(path)/Contents/\($0)/") && program.contains(".appex/") }
        }
    }

    private enum Access { case free, password, permission }

    private static func access(to app: URL) -> Access {
        if exists(app.appendingPathComponent("Contents/Library/SystemExtensions")) { return .password }
        // Moving a folder needs write access to the folder itself, not just to where it lies.
        if Darwin.access(app.path, W_OK) == 0 { return .free }
        var info = stat()
        return errno == EPERM && lstat(app.path, &info) == 0 && info.st_uid == getuid() ? .permission : .password
    }

    /// App path to cask. Homebrew leaves a link to each app it installed at Caskroom/name/version/.
    static func homebrewCasks(prefixes: [String] = ["/opt/homebrew", "/usr/local"]) -> [String: HomebrewCask] {
        var casks: [String: HomebrewCask] = [:]
        for prefix in prefixes {
            for cask in children(of: URL(fileURLWithPath: prefix + "/Caskroom")) {
                for link in children(of: cask).flatMap(children(of:)) where link.pathExtension == "app" && isLink(link) {
                    casks[link.resolvingSymlinksInPath().path] = HomebrewCask(name: cask.lastPathComponent, prefix: URL(fileURLWithPath: prefix))
                }
            }
        }
        return casks
    }

    // MARK: Files

    private static func children(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey])) ?? []
    }

    static func exists(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0
    }

    static func isLink(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_mode & S_IFMT == S_IFLNK
    }
}
