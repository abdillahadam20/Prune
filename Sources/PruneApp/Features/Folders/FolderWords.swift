import AppKit
import PruneCore
import SwiftUI

extension FolderEntry.Kind {
    var title: String {
        switch self {
        case .folder: tr("Folders", "Folder")
        case .installer: tr("Installers", "Installer")
        case .video: tr("Videos", "Video")
        case .picture: tr("Pictures", "Gambar")
        case .document: tr("Documents", "Dokumen")
        case .archive: tr("Archives", "Arsip")
        case .other: tr("Other", "Lainnya")
        }
    }

    var symbol: String {
        switch self {
        case .folder: "folder"
        case .installer: "shippingbox"
        case .video: "film"
        case .picture: "photo"
        case .document: "doc.text"
        case .archive: "archivebox"
        case .other: "doc"
        }
    }

    var tint: Color {
        switch self {
        case .folder: Theme.blue
        case .installer: Theme.amber
        case .video: Theme.violet
        case .picture: Theme.green
        case .document: Theme.teal
        case .archive: Theme.brown
        case .other: Theme.dim
        }
    }
}

extension FolderEntry.Group {
    var title: String {
        switch self {
        case .installer: tr("Installers", "Installer")
        case .twin: tr("Same file twice", "File kembar")
        case .unpacked: tr("Archives already opened", "Arsip yang sudah dibuka")
        case .screenshot: tr("Old screenshots", "Tangkapan layar lama")
        case .untouched: tr("Not opened for long", "Lama tidak dibuka")
        case .rest: tr("Everything else", "Sisanya")
        }
    }

    var reason: String {
        switch self {
        case .installer: tr("Usually not needed once the app is installed.", "Biasanya tidak dibutuhkan lagi setelah app-nya terpasang.")
        case .twin: tr("Exactly the same as another file here. One stays.", "Isinya sama persis dengan file lain di sini. Satu tetap disimpan.")
        case .unpacked: tr("A folder or app of the same name is next to it.", "Folder atau app dengan nama yang sama ada di sebelahnya.")
        case .screenshot: tr("Older than 30 days.", "Umurnya lebih dari 30 hari.")
        case .untouched: tr("Not opened or changed for over 6 months.", "Lebih dari 6 bulan tidak dibuka atau diubah.")
        case .rest: tr("Used lately, or nothing says it may go. Look for yourself.", "Baru dipakai, atau tidak ada tanda boleh dihapus. Lihat sendiri dulu.")
        }
    }

    var tint: Color {
        switch self {
        case .installer: Theme.amber
        case .twin: Theme.teal
        case .unpacked: Theme.brown
        case .screenshot: Theme.green
        case .untouched: Theme.violet
        case .rest: Theme.dim
        }
    }
}

extension FolderEntry {
    var tint: Color { kind.tint }

    var lastUsed: String { tr("last used ", "terakhir dipakai ") + ago(touchedAt) }

    /// What it is, in a few words.
    var about: String {
        var text = fileCount.map { counted($0, "file", "file") + tr(" inside", " di dalamnya") } ?? url.pathExtension.uppercased()
        if text.isEmpty { text = "File" }
        if let twin { text += tr(", same as ", ", sama dengan ") + twin.lastPathComponent }
        return isInCloud ? text + tr(", in iCloud", ", ada di iCloud") : text
    }

    var whyNot: String? {
        switch blocker {
        case .project: tr("Part of a git project. Prune only deletes those as a whole task.", "Bagian dari proyek git. Prune hanya menghapusnya sebagai satu pekerjaan utuh.")
        case .system: tr("Belongs to macOS, so it stays.", "Bawaan macOS, jadi tidak bisa dihapus dari sini.")
        case .cloud: tr("Only in iCloud. It takes no space here, and deleting it would remove it from your other devices too.", "Hanya ada di iCloud. Tidak memakan ruang di sini, dan kalau dihapus ikut hilang di perangkatmu yang lain.")
        case .unreadable: tr("Prune cannot read all of it, so it stays.", "Tidak semua isinya bisa dibaca, jadi tidak bisa dihapus dari sini.")
        case nil: nil
        }
    }

    @MainActor func showInFinder() { NSWorkspace.shared.activateFileViewerSelecting([url]) }
}

extension Collection where Element == FolderEntry {
    /// How much each kind takes, in a fixed order, so that a colour is always at the same place.
    var byKind: [(kind: FolderEntry.Kind, count: Int, bytes: Int64)] {
        FolderEntry.Kind.allCases.compactMap { kind in
            let entries = filter { $0.kind == kind }
            return entries.isEmpty ? nil : (kind, entries.count, entries.total)
        }
    }
}
