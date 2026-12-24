import Darwin
import Foundation

/// Disk space a folder takes, reading only file metadata.
public struct FolderSize: Sendable {
    private struct FileID: Hashable {
        var device: Int32
        var inode: UInt64
    }
    private struct Linked {
        var bytes: Int64
        var links: Int
        var seen: Int
    }

    private var plain: Int64 = 0
    private var linked: [FileID: Linked] = [:]

    /// Every file counted once, however many hard links point at it. Matches `du`.
    public var total: Int64 { linked.values.reduce(plain) { $0 + $1.bytes } }

    /// What deleting the folder frees at most: a file also linked from elsewhere stays on disk.
    /// APFS clones look like normal files, so the real gain can be smaller.
    public var freeable: Int64 { linked.values.reduce(plain) { $1.seen >= $1.links ? $0 + $1.bytes : $0 } }

    public static let zero = FolderSize()

    public static func + (a: FolderSize, b: FolderSize) -> FolderSize {
        var sum = a
        sum.plain += b.plain
        sum.linked.merge(b.linked) { Linked(bytes: $0.bytes, links: $0.links, seen: $0.seen + $1.seen) }
        return sum
    }

    /// Stays on the folder's own disk and never follows symlinks. Unreadable folders and what is off limits count as empty.
    public static func measure(_ folder: URL) -> FolderSize {
        var size = FolderSize()
        guard !OffLimits.contains(folder), let path = strdup(folder.path) else { return size }
        defer { free(path) }
        var paths: [UnsafeMutablePointer<CChar>?] = [path, nil]
        guard let tree = fts_open(&paths, FTS_PHYSICAL | FTS_NOCHDIR | FTS_XDEV, nil) else { return size }
        defer { fts_close(tree) }
        while let entry = fts_read(tree) {
            if Int32(entry.pointee.fts_info) == FTS_D, OffLimits.contains(path: String(cString: entry.pointee.fts_path)) {
                fts_set(tree, entry, FTS_SKIP)
                continue
            }
            switch Int32(entry.pointee.fts_info) {
            case FTS_DP, FTS_NS, FTS_ERR, FTS_DC: continue
            default: break
            }
            guard let info = entry.pointee.fts_statp?.pointee else { continue }
            let bytes = Int64(info.st_blocks) * 512
            if info.st_nlink > 1, info.st_mode & S_IFMT == S_IFREG {
                size.linked[FileID(device: info.st_dev, inode: info.st_ino),
                            default: Linked(bytes: bytes, links: Int(info.st_nlink), seen: 0)].seen += 1
            } else {
                size.plain += bytes
            }
        }
        return size
    }
}
