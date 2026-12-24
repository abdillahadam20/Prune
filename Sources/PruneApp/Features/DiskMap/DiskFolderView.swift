import AppKit
import PruneCore
import SwiftUI

/// One hidden folder: what is in it, and whether it can go. Folders inside open on the same page.
struct DiskFolderView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let folder: DiskFolder
    /// Names of the folders opened inside this one, outermost first.
    @State private var trail: [String] = []
    /// What is in the last of them; nil while it is being measured.
    @State private var inner: [DiskFolder.Part]?

    private var path: String { ([folder.path] + trail).filter { !$0.isEmpty }.joined(separator: "/") }
    private var url: URL { path.isEmpty ? state.mapRoot : state.mapRoot.appendingPathComponent(path) }
    private var parts: [DiskFolder.Part]? { trail.isEmpty ? folder.parts : inner }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 18) {
                    BackLink(title: trail.isEmpty ? tr("Disk map", "Jelajah disk") : trail.dropLast().last ?? folder.title) {
                        if trail.isEmpty { state.openedDiskFolder = nil } else { open(trail.dropLast()) }
                    }
                    DetailHeader(pill: folder.group.title, symbol: "folder.fill", tint: folder.group.tint,
                                 title: trail.last ?? folder.title, subtitle: state.mapPath(path),
                                 statement: trail.isEmpty ? statement : tr("Part of \(folder.title).", "Bagian dari \(folder.title)."),
                                 advice: trail.isEmpty ? advice : innerAdvice)
                }
                FactGrid {
                    Fact("internaldrive", tr("Size", "Ukuran"), parts.map { ByteFormat.gigabytes($0.reduce(0) { $0 + $1.bytes }) } ?? "…")
                    if trail.isEmpty, let item = state.planItem(for: folder) {
                        Fact("sparkles", tr("Can be cleaned now", "Bisa dibersihkan sekarang"), ByteFormat.gigabytes(item.bytes))
                    }
                    Fact("square.stack", tr("Items inside", "Isi folder"), parts.map { "\($0.count)" } ?? "…")
                }
                HStack(spacing: 12) {
                    ActionButton(title: tr("Show in Finder", "Tampilkan di Finder"), symbol: "folder") { NSWorkspace.shared.open(url) }
                    if trail.isEmpty, let item = state.planItem(for: folder) {
                        let planned = state.isPlanned(item)
                        ActionButton(title: planned ? tr("In the plan", "Ada di rencana") : tr("Add to plan", "Masukkan ke rencana"),
                                     symbol: planned ? "checkmark" : "plus", prominent: !planned) { state.toggle(item) }
                            .disabled(state.isRunningPlan)
                    }
                }
                if let parts {
                    PartList(parts: parts) { open(trail + [$0]) }
                } else {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(tr("Measuring sizes…", "Menghitung ukuran…")).foregroundStyle(Theme.dim)
                    }
                }
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 30)
            .padding(.bottom, 48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // A new page starts at the top.
        .id(path)
        .task(id: path) {
            guard !trail.isEmpty else { return }
            let found = await DiskMapScanner.contents(of: url)
            if !Task.isCancelled { inner = found }
        }
    }

    private var statement: String {
        state.pickedVolume.map { tr("This is on the disk \($0.name).", "Ini ada di disk \($0.name).") } ?? folder.group.statement
    }

    private func open(_ names: [String]) {
        inner = nil
        trail = names
    }

    private var innerAdvice: String {
        if case .cache = folder.kind {
            return tr("Here you can only look. It is cleaned together with \(folder.title), unless its app is open or it belongs to macOS.",
                      "Di sini kamu hanya bisa melihat. Bagian ini ikut dibersihkan bersama \(folder.title), kecuali app-nya sedang terbuka atau milik macOS.")
        }
        return tr("Here you can only look. Prune does not delete anything in it.", "Di sini kamu hanya bisa melihat. Prune tidak menghapus isinya.")
    }

    private var advice: String {
        if state.pickedVolume != nil { return DiskFolder.ownFilesNote }
        return switch folder.kind {
        case .cache:
            state.planItem(for: folder) == nil
                ? tr("Nothing in it can be cleaned right now, because its app or tool is running.", "Belum ada yang bisa dibersihkan sekarang, karena app atau alatnya sedang jalan.")
                : tr("Files of open apps and of macOS are skipped, so not all of it goes.", "File milik app yang sedang terbuka dan milik macOS dilewati, jadi tidak semuanya terhapus.")
        case .tool:
            tr("Remove old versions, emulators or extensions from within the tool. Deleting the folder by hand can break it, so Prune does not offer that.",
               "Hapus versi, emulator, atau ekstensi lama dari dalam alatnya. Menghapus foldernya langsung bisa merusak alat itu, jadi Prune tidak menawarkannya.")
        case .data:
            tr("Settings and data live here, and nothing brings them back once deleted. Prune only shows it.",
               "Isinya pengaturan dan data yang tidak bisa kembali kalau dihapus. Prune hanya menampilkannya.")
        }
    }
}

/// Folders can be opened; files are only listed.
private struct PartList: View {
    let parts: [DiskFolder.Part]
    let open: (String) -> Void
    @State private var showsAll = false
    private let shown = 30

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("What is inside", "Isinya"), remark: "\(parts.count)")
            if parts.isEmpty {
                Text(tr("This folder is empty, or macOS does not let Prune read it.", "Folder ini kosong, atau macOS tidak mengizinkan Prune membacanya."))
                    .font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 14)
            }
            ForEach(showsAll ? parts : Array(parts.prefix(shown)), id: \.name) { part in
                if part.isFolder {
                    Button { open(part.name) } label: { row(part) }.buttonStyle(RowStyle())
                } else {
                    row(part)
                }
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            if parts.count > shown, !showsAll {
                Button { showsAll = true } label: {
                    Text(tr("Show \(parts.count - shown) more", "Tampilkan \(parts.count - shown) lagi"))
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.accent).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .padding(.top, 14)
            }
        }
    }

    private func row(_ part: DiskFolder.Part) -> some View {
        HStack(spacing: 12) {
            Image(systemName: part.isFolder ? "folder.fill" : "doc").font(.system(size: 13)).foregroundStyle(Theme.faint).frame(width: 18)
            Text(part.name).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(ByteFormat.gigabytes(part.bytes)).foregroundStyle(Theme.dim).fixedSize()
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.faint)
                .opacity(part.isFolder ? 1 : 0)
        }
        .font(.system(size: 13.5))
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

enum DiskGroup: CaseIterable {
    case cache, tool, data

    var title: String {
        switch self {
        case .cache: tr("Can be cleaned", "Boleh dibersihkan")
        case .tool: tr("Clean in its tool", "Atur dari alatnya")
        case .data: tr("View only", "Hanya dilihat")
        }
    }

    var statement: String {
        switch self {
        case .cache: tr("These are temporary files that are built again when needed.", "Ini file sementara yang dibuat lagi saat dibutuhkan.")
        case .tool: tr("A developer tool keeps its downloads here.", "Tempat alat developer menyimpan unduhannya.")
        case .data: tr("Apps and tools keep their settings and data here.", "Tempat app dan alat menyimpan pengaturan dan datanya.")
        }
    }

    var symbol: String {
        switch self {
        case .cache: "clock.arrow.circlepath"
        case .tool: "wrench.and.screwdriver"
        case .data: "folder"
        }
    }

    var tint: Color {
        switch self {
        case .cache: Theme.green
        case .tool: Theme.amber
        case .data: Theme.blue
        }
    }
}

extension DiskFolder {
    var group: DiskGroup {
        switch kind {
        case .cache: .cache
        case .tool: .tool
        case .data: .data
        }
    }

    static var ownFilesNote: String {
        tr("These are your own files. Prune only shows how much room they take.", "Ini file kamu sendiri. Prune hanya menunjukkan ukurannya.")
    }

    var title: String {
        if case .cache(let kind) = kind { return kind.name }
        if path.isEmpty { return tr("Files outside folders", "File di luar folder") }
        return switch path {
        case "Library/Application Support": tr("App data", "Data app")
        case "Library/Android": "Android SDK"
        case "Library/Developer": tr("Xcode data", "Data Xcode")
        case ".android": tr("Android emulators", "Emulator Android")
        case ".vscode": "VS Code"
        case ".claude": "Claude Code"
        case ".nvm": tr("Node versions", "Versi Node")
        case ".config": tr("Tool settings", "Pengaturan alat")
        case ".local": tr("Installed tools", "Alat terpasang")
        default: path
        }
    }
}

extension AppState {
    /// The cleaning row for this folder, when there is something to clean.
    func planItem(for folder: DiskFolder) -> PlanItem? {
        guard case .cache(let kind) = folder.kind else { return nil }
        return cleanItems.first { $0.target == .cache(kind) }
    }

    func cleanNote(for folder: DiskFolder) -> String? {
        guard case .cache = folder.kind else { return nil }
        guard let item = planItem(for: folder) else { return storage == nil ? nil : tr("In use now", "Sedang dipakai") }
        return tr("\(ByteFormat.gigabytes(item.bytes)) can go", "\(ByteFormat.gigabytes(item.bytes)) bisa dihapus")
    }
}
