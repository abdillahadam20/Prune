import CoreServices
import CryptoKit
import Darwin
import Foundation

/// Lists what lies in a folder and puts it in groups with a reason. Only reads.
public enum FolderContentsScanner {
    static let screenshotAge: TimeInterval = 30 * 24 * 3600
    static let untouchedAge: TimeInterval = 180 * 24 * 3600

    private static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .contentModificationDateKey, .addedToDirectoryDateKey, .creationDateKey,
    ]

    public static func scan(_ folder: URL, home: URL = FileManager.default.homeDirectoryForCurrentUser, now: Date = Date()) async -> FolderContents {
        guard !OffLimits.contains(folder),
              let children = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles)
        else { return FolderContents(url: folder, isReadable: false, entries: []) }
        let around = blocker(around: folder, home: home)
        var entries = await withTaskGroup(of: FolderEntry?.self) { group in
            for child in children { group.addTask { entry(child, around: around, home: home, now: now) } }
            return await group.reduce(into: [FolderEntry]()) { if let found = $1 { $0.append(found) } }
        }
        entries.sort { $0.bytes == $1.bytes ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : $0.bytes > $1.bytes }
        sort(&entries, now: now)
        return FolderContents(url: folder, isReadable: true, entries: entries)
    }

    /// The same entry as it is now; nil when it is gone or something Prune does not list. Its group is not looked up again.
    static func again(_ entry: FolderEntry, home: URL = FileManager.default.homeDirectoryForCurrentUser) -> FolderEntry? {
        let url = entry.url
        return self.entry(url, around: blocker(around: url.deletingLastPathComponent(), home: home), home: home, now: Date())
    }

    // MARK: One entry

    private static func entry(_ url: URL, around: FolderEntry.Blocker?, home: URL, now: Date) -> FolderEntry? {
        // Values of a URL are remembered, and the check before deleting needs those of this moment.
        var url = url
        url.removeAllCachedResourceValues()
        // Office leaves "~$" files next to an open document.
        guard !url.lastPathComponent.hasPrefix("~$"), !OffLimits.contains(url), !OffLimits.isMediaFolder(url, home: home),
              let values = try? url.resourceValues(forKeys: keys), values.isSymbolicLink != true
        else { return nil }
        let isFolder = values.isDirectory == true && values.isPackage != true
        let changed = values.contentModificationDate ?? .distantPast
        // Added counts too: a downloaded file often carries the date it was made on someone else's computer.
        let added = values.addedToDirectoryDate ?? values.creationDate ?? .distantPast
        var entry = FolderEntry(url: url, kind: isFolder ? .folder : kind(of: url), bytes: FolderSize.measure(url).total,
                                changedAt: changed, touchedAt: max(changed, added, lastOpened(url)))
        entry.blocker = around ?? (OffLimits.isProtected(url, home: home) ? .system : nil)
        if values.isDirectory == true {
            let inside = inside(url)
            if isFolder { entry.fileCount = inside.files }
            entry.changedAt = max(changed, inside.newest)
            entry.touchedAt = max(entry.touchedAt, inside.newest)
            entry.isInCloud = inside.isInCloud
            if entry.blocker == nil { entry.blocker = inside.holdsProject ? .project : inside.isUnreadable ? .unreadable : nil }
        } else {
            entry.isInCloud = isInCloud(url)
        }
        if entry.blocker == nil, entry.isInCloud { entry.blocker = .cloud }
        return entry
    }

    private struct Inside {
        var files = 0
        var newest = Date.distantPast
        var holdsProject = false
        var isUnreadable = false
        var isInCloud = false
    }

    /// Hidden files count as well: they go along when the folder is deleted.
    private static func inside(_ folder: URL) -> Inside {
        var found = Inside()
        guard let path = strdup(folder.path) else { return found }
        defer { free(path) }
        var paths: [UnsafeMutablePointer<CChar>?] = [path, nil]
        guard let tree = fts_open(&paths, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return found }
        defer { fts_close(tree) }
        while let entry = fts_read(tree) {
            let kind = Int32(entry.pointee.fts_info)
            if kind == FTS_DP { continue }
            let path = String(cString: entry.pointee.fts_path)
            if kind == FTS_D, OffLimits.contains(path: path) { fts_set(tree, entry, FTS_SKIP); continue }
            if path.hasSuffix("/.git") { found.holdsProject = true }
            if kind == FTS_DNR || kind == FTS_ERR { found.isUnreadable = true }
            guard kind != FTS_D, let info = entry.pointee.fts_statp?.pointee, kind != FTS_NS else { continue }
            if info.st_flags & UInt32(SF_DATALESS) != 0 { found.isInCloud = true }
            guard !path.hasSuffix("/.DS_Store") else { continue }
            found.files += 1
            found.newest = max(found.newest, Date(timeIntervalSince1970: Double(info.st_mtimespec.tv_sec)))
        }
        return found
    }

    private static func isInCloud(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && info.st_flags & UInt32(SF_DATALESS) != 0
    }

    /// Spotlight remembers when a file was last opened.
    private static func lastOpened(_ url: URL) -> Date {
        guard let item = MDItemCreateWithURL(nil, url as CFURL) else { return .distantPast }
        return MDItemCopyAttribute(item, kMDItemLastUsedDate) as? Date ?? .distantPast
    }

    /// Set when nothing in the folder may be picked one by one.
    private static func blocker(around folder: URL, home: URL) -> FolderEntry.Blocker? {
        if OffLimits.isSystemPlace(folder, home: home) { return .system }
        var place = folder.standardizedFileURL
        while place.path != "/" {
            if FileManager.default.fileExists(atPath: place.appendingPathComponent(".git").path) { return .project }
            place.deleteLastPathComponent()
        }
        return nil
    }

    // MARK: Kinds and groups

    private static let extensions: [FolderEntry.Kind: Set<String>] = [
        .installer: ["dmg", "pkg", "mpkg", "xip", "exe", "msi"],
        .video: ["mp4", "mov", "m4v", "mkv", "avi", "webm", "wmv", "mpg", "mpeg"],
        .picture: ["png", "jpg", "jpeg", "heic", "heif", "gif", "webp", "tiff", "tif", "bmp", "svg", "raw", "dng", "psd", "avif"],
        .document: ["pdf", "doc", "docx", "xls", "xlsx", "csv", "ppt", "pptx", "txt", "md", "rtf", "rtfd", "odt", "ods", "odp",
                    "pages", "numbers", "key", "epub"],
        .archive: ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "zst"],
    ]

    static func kind(of url: URL) -> FolderEntry.Kind {
        let ending = url.pathExtension.lowercased()
        return FolderEntry.Kind.allCases.first { extensions[$0]?.contains(ending) == true } ?? .other
    }

    private static func sort(_ entries: inout [FolderEntry], now: Date) {
        let twins = twins(among: entries)
        let unpacked = Set(entries.filter { $0.kind == .folder || $0.url.pathExtension.lowercased() == "app" }.filter { $0.bytes > 0 }
            .map { ($0.kind == .folder ? $0.name : $0.url.deletingPathExtension().lastPathComponent).lowercased() })
        for index in entries.indices where entries[index].blocker == nil {
            let entry = entries[index]
            let age = now.timeIntervalSince(entry.touchedAt)
            if entry.kind == .installer {
                entries[index].group = .installer
            } else if let twin = twins[entry.url] {
                entries[index].group = .twin
                entries[index].twin = twin
            } else if entry.kind == .archive, unpacked.contains(stem(of: entry.name)) {
                entries[index].group = .unpacked
            } else if entry.kind == .picture, age > screenshotAge, isScreenshot(entry.url) {
                entries[index].group = .screenshot
            } else if age > untouchedAge {
                entries[index].group = .untouched
            }
        }
    }

    /// "Photos.tar.gz" was packed from "Photos".
    private static func stem(of name: String) -> String {
        var name = name.lowercased() as NSString
        name = name.deletingPathExtension as NSString
        return name.pathExtension == "tar" ? name.deletingPathExtension : name as String
    }

    /// macOS marks its own screenshots, whatever language they are named in.
    private static func isScreenshot(_ url: URL) -> Bool {
        if getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, XATTR_NOFOLLOW) > 0 { return true }
        let name = url.lastPathComponent.lowercased()
        return ["screenshot", "screen shot", "tangkapan layar"].contains(where: name.hasPrefix)
    }

    // MARK: Twins

    /// Files that are the same byte for byte as one that stays. Files in iCloud only are left out: comparing would download them.
    private static func twins(among entries: [FolderEntry]) -> [URL: URL] {
        let files = entries.filter { $0.fileCount == nil && $0.kind != .installer && !$0.isInCloud && $0.blocker == nil }
        var found: [URL: URL] = [:]
        for (size, same) in Dictionary(grouping: files, by: { length(of: $0.url) }) where size ?? 0 > 0 && same.count > 1 {
            for equal in Dictionary(grouping: same, by: { digest(of: $0.url) }) where equal.key != nil && equal.value.count > 1 {
                // "photo.jpg" stays and "photo (1).jpg" goes; with names as long, the older one stays.
                let ordered = equal.value.sorted {
                    ($0.name.count, $0.touchedAt, $0.name) < ($1.name.count, $1.touchedAt, $1.name)
                }
                for extra in ordered.dropFirst() { found[extra.url] = ordered[0].url }
            }
        }
        return found
    }

    /// Nil for anything but a plain file.
    private static func length(of url: URL) -> Int64? {
        var info = stat()
        guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        return info.st_size
    }

    private static func digest(of url: URL) -> SHA256.Digest? {
        guard let file = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? file.close() }
        var hash = SHA256()
        do {
            while try autoreleasepool(invoking: {
                guard let part = try file.read(upToCount: 4 << 20), !part.isEmpty else { return false }
                hash.update(data: part)
                return true
            }) {}
        } catch { return nil }
        return hash.finalize()
    }

    /// Looked at again right before one of them is deleted.
    static func areTwins(_ a: URL, _ b: URL) -> Bool {
        guard a.standardizedFileURL != b.standardizedFileURL, !isInCloud(a), !isInCloud(b),
              let size = length(of: a), size > 0, size == length(of: b), let digest = digest(of: a) else { return false }
        return digest == self.digest(of: b)
    }
}
