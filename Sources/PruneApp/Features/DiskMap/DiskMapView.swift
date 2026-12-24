import AppKit
import PruneCore
import SwiftUI

struct DiskMapView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var card: Card = .map
    /// Path of the selected tile. Starts with the largest folder.
    @State private var selectedPath: String?

    private enum Card: Hashable {
        case map, largest, cleanable
    }

    var body: some View {
        if let opened = state.shownMap?.first(where: { $0.path == state.openedDiskFolder }) {
            DiskFolderView(folder: opened).id(state.mapPath(opened.path))
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ScreenHeader(title: title, subtitle: subtitle) {
                        if state.shownMap != nil { scanButton }
                    }
                    VStack(alignment: .leading, spacing: 28) {
                        if !state.volumes.isEmpty { DriveStrip() }
                        if let folders = state.shownMap {
                            cards(folders)
                            content(folders)
                        } else {
                            start
                        }
                    }
                    .padding(.horizontal, layout.gutter)
                }
                .padding(.bottom, 48)
            }
            // Another disk has nothing to clean, so that card may not stay chosen.
            .onChange(of: state.pickedVolume?.id) { card = .map }
        }
    }

    private var title: String {
        guard let folders = state.shownMap else { return tr("Disk map", "Jelajah disk") }
        let total = ByteFormat.gigabytes(folders.reduce(0) { $0 + $1.bytes })
        if let volume = state.pickedVolume { return tr("\(total) on \(volume.name)", "\(total) di \(volume.name)") }
        return tr("\(total) in hidden folders", "\(total) di folder tersembunyi")
    }

    private var subtitle: String {
        if state.pickedVolume != nil { return tr("Everything on this disk is yours. Prune only shows it.", "Semua di disk ini milikmu. Prune hanya menampilkannya.") }
        return state.diskMap == nil
            ? tr("Finder does not show these folders, but they can hold a lot.", "Folder ini tidak terlihat di Finder, padahal isinya bisa besar.")
            : tr("Green can be cleaned. Leave blue alone.", "Hijau boleh dibersihkan. Biru sebaiknya dibiarkan.")
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(state.pickedVolume != nil ? tr("Prune measures the folders on this disk. It only reads sizes and names. macOS may ask whether Prune may look at it.", "Prune mengukur folder di disk ini. Yang dibaca hanya ukuran dan nama. macOS bisa bertanya apakah Prune boleh melihatnya.")
                : tr("Prune measures the folders whose names start with a dot, such as .cache and .config, and the app data in Library. It only reads sizes and names, and nothing changes.",
                    "Prune mengukur folder yang namanya diawali titik, seperti .cache dan .config, juga data app di Library. Yang dibaca hanya ukuran dan nama, dan tidak ada yang berubah."))
                .font(.system(size: 15)).lineSpacing(3).foregroundStyle(Theme.dim).frame(maxWidth: 520, alignment: .leading)
            if state.isMappingShown {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(tr("Measuring folders…", "Mengukur folder…")).foregroundStyle(Theme.dim)
                }
                .frame(height: 38)
            } else {
                ActionButton(title: state.pickedVolume == nil ? tr("Measure hidden folders", "Ukur folder tersembunyi") : tr("Measure this disk", "Ukur disk ini"), symbol: "magnifyingglass", prominent: true) {
                    Task { await state.mapShown() }
                }
            }
        }
    }

    private var scanButton: some View {
        Button { Task { await state.mapShown() } } label: { Label(tr("Scan again", "Pindai ulang"), systemImage: "arrow.clockwise") }
            .buttonStyle(QuietButtonStyle())
            .disabled(state.isMappingShown)
    }

    private func cards(_ folders: [DiskFolder]) -> some View {
        let cleanable = cleanFolders(folders)
        // Only what may go right now, which is less than the folders hold.
        let cleanSum = state.storage == nil ? nil : cleanable.compactMap { state.planItem(for: $0)?.bytes }.reduce(0, +)
        let first = folders.first
        return ToolCards(cards: [
            ToolCard(id: Card.map, symbol: "square.grid.2x2", title: tr("Map", "Peta"),
                     note: state.pickedVolume == nil ? tr("all hidden folders", "semua folder tersembunyi") : tr("all folders on this disk", "semua folder di disk ini")),
            ToolCard(id: Card.largest, symbol: "folder", title: tr("Largest", "Terbesar"),
                     note: first?.title ?? "", value: first.map { ByteFormat.gigabytes($0.bytes) }),
            ToolCard(id: Card.cleanable, symbol: "wrench.and.screwdriver", title: tr("Can be cleaned", "Bisa dibersihkan"),
                     note: cleanable.isEmpty ? tr("nothing on this disk", "tidak ada di disk ini") : tr("in ", "di ") + counted(cleanable.count, "folder", "folder"),
                     value: cleanSum.map { ByteFormat.gigabytes($0) }, isEnabled: !cleanable.isEmpty),
        ], selection: $card)
    }

    /// The group whose tint is green today: the caches Prune may clean.
    private func cleanFolders(_ folders: [DiskFolder]) -> [DiskFolder] {
        folders.filter { $0.group == .cache }
    }

    @ViewBuilder private func content(_ folders: [DiskFolder]) -> some View {
        switch card {
        case .map:
            mapContent(folders)
        case .largest:
            VStack(alignment: .leading, spacing: 28) {
                DiskList(folders: folders)
                if state.pickedVolume == nil { notCountedNote }
            }
        case .cleanable:
            VStack(alignment: .leading, spacing: 28) {
                DiskList(folders: cleanFolders(folders))
                notCountedNote
            }
        }
    }

    private func mapContent(_ folders: [DiskFolder]) -> some View {
        let total = folders.reduce(0) { $0 + $1.bytes }
        let selected = folders.first { $0.path == selectedPath } ?? folders.first
        return SplitView {
            VStack(alignment: .leading, spacing: 16) {
                DiskTiles(folders: folders, selected: selected?.path) { path in
                    if selected?.path == path {
                        state.openedDiskFolder = path
                    } else {
                        selectedPath = path
                    }
                }
                .frame(height: layout.isCompact ? 420 : 500)
                legend(folders)
            }
        } right: {
            if let selected {
                folderPanel(selected, total: total)
            }
        }
        .onAppear {
            if let picked = selectedPath, folders.contains(where: { $0.path == picked }) { return }
            selectedPath = folders.first?.path
        }
        .onChange(of: folders.map(\.path)) { _, paths in
            if let picked = selectedPath, paths.contains(picked) { return }
            selectedPath = paths.first
        }
    }

    private func folderPanel(_ folder: DiskFolder, total: Int64) -> some View {
        let tint = folder.group.tint
        let shown = Array(folder.parts.prefix(5))
        let rest = folder.parts.dropFirst(5).reduce(0) { $0 + $1.bytes }
        func fade(_ index: Int) -> Color { tint.opacity(1 - Double(index) * 0.16) }
        var bar: [(share: Double, color: Color)] = shown.enumerated().map { (Double($1.bytes), fade($0)) }
        var lines: [SidePanel<FolderButtons>.Line] = shown.enumerated().map {
            .init(id: $1.name, color: fade($0), value: ByteFormat.gigabytes($1.bytes))
        }
        if rest > 0 {
            bar.append((Double(rest), tint.opacity(0.2)))
            lines.append(.init(id: tr("Others", "Lainnya"), color: tint.opacity(0.2), value: ByteFormat.gigabytes(rest)))
        }
        let share = total > 0 ? Double(folder.bytes) / Double(total) : 0
        let percent = share.formatted(.percent.precision(.fractionLength(0)).locale(Language.current.locale))
        return SidePanel(
            title: folder.title,
            headline: ByteFormat.gigabytes(folder.bytes),
            caption: percent + " " + tr("of what was measured", "dari yang diukur"),
            bar: bar,
            lines: lines,
            note: panelNote(for: folder)) {
            FolderButtons(folder: folder)
        }
    }

    /// The same sentence DiskFolderView gives for folders that should be left alone.
    private func panelNote(for folder: DiskFolder) -> String {
        if state.pickedVolume != nil { return DiskFolder.ownFilesNote }
        if let note = state.cleanNote(for: folder) { return note }
        switch folder.kind {
        case .cache:
            return state.planItem(for: folder) == nil
                ? tr("Nothing in it can be cleaned right now, because its app or tool is running.",
                     "Belum ada yang bisa dibersihkan sekarang, karena app atau alatnya sedang jalan.")
                : tr("Files of open apps and of macOS are skipped, so not all of it goes.",
                     "File milik app yang sedang terbuka dan milik macOS dilewati, jadi tidak semuanya terhapus.")
        case .tool:
            return tr("Remove old versions, emulators or extensions from within the tool. Deleting the folder by hand can break it, so Prune does not offer that.",
                      "Hapus versi, emulator, atau ekstensi lama dari dalam alatnya. Menghapus foldernya langsung bisa merusak alat itu, jadi Prune tidak menawarkannya.")
        case .data:
            return tr("Settings and data live here, and nothing brings them back once deleted. Prune only shows it.",
                      "Isinya pengaturan dan data yang tidak bisa kembali kalau dihapus. Prune hanya menampilkannya.")
        }
    }

    private func legend(_ folders: [DiskFolder]) -> some View {
        HStack(spacing: 24) {
            ForEach(DiskGroup.allCases, id: \.self) { group in
                let bytes = folders.filter { $0.group == group }.reduce(0) { $0 + $1.bytes }
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(group.tint).frame(width: 10, height: 10)
                    Text(group.title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(ByteFormat.gigabytes(bytes)).font(.system(size: 13.5)).foregroundStyle(Theme.dim)
                }
                .lineLimit(1)
            }
        }
    }

    private var notCountedNote: some View {
        Text(tr("Mail, Photos, Music and data that macOS protects for other apps are not counted.", "Mail, Photos, Music, dan data app lain yang dilindungi macOS tidak ikut dihitung."))
            .font(.system(size: 13)).foregroundStyle(Theme.dim)
    }
}

private struct FolderButtons: View {
    @Environment(AppState.self) private var state
    let folder: DiskFolder

    var body: some View {
        let url = folder.path.isEmpty ? state.mapRoot : state.mapRoot.appendingPathComponent(folder.path)
        HStack(spacing: 8) {
            ActionButton(title: tr("See inside", "Lihat isinya"), symbol: "arrow.right", prominent: true) {
                state.openedDiskFolder = folder.path
            }
            ActionButton(title: tr("Show in Finder", "Buka di Finder"), symbol: "folder") {
                NSWorkspace.shared.open(url)
            }
        }
        .padding(.top, 18)
    }
}

private struct DiskList: View {
    let folders: [DiskFolder]
    @State private var showsAll = false
    private let shownRows = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Largest folders", "Folder terbesar"), remark: counted(folders.count, "folder", "folder"))
            let largest = Double(folders.first?.bytes ?? 1)
            ForEach(showsAll ? folders : Array(folders.prefix(shownRows))) { folder in
                DiskRow(folder: folder, share: Double(folder.bytes) / largest)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            if folders.count > shownRows, !showsAll {
                Button { showsAll = true } label: {
                    Text(tr("Show \(folders.count - shownRows) smaller folders", "Tampilkan \(folders.count - shownRows) folder lain yang lebih kecil"))
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.accent).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .padding(.top, 14)
            }
        }
    }
}

private struct DiskRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let folder: DiskFolder
    let share: Double

    var body: some View {
        HStack(spacing: 14) {
            if let item = state.planItem(for: folder) {
                Button { state.toggle(item) } label: { CheckBox(isOn: state.isPlanned(item)).padding(6).contentShape(Rectangle()) }
                    .buttonStyle(RowStyle())
                    .disabled(state.isRunningPlan)
                    .padding(-6)
                    .accessibilityLabel(folder.title)
                    .accessibilityAddTraits(state.isPlanned(item) ? .isSelected : [])
            } else {
                Image(systemName: "lock").font(.system(size: 12)).foregroundStyle(Theme.faint).frame(width: 16)
            }
            Button { state.openedDiskFolder = folder.path } label: { row }.buttonStyle(RowStyle())
        }
    }

    private var row: some View {
        HStack(spacing: 14) {
            Image(systemName: "folder.fill").font(.system(size: 17)).foregroundStyle(folder.group.tint).frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(folder.title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                if folder.title != folder.path, !folder.path.isEmpty {
                    Text(state.mapPath(folder.path)).font(.system(size: 12.5)).foregroundStyle(Theme.dim).truncationMode(.middle)
                }
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(state.cleanNote(for: folder) ?? folder.group.title).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                .frame(width: 150, alignment: .leading)
            if !layout.isCompact {
                Capsule().fill(Theme.track)
                    .overlay(alignment: .leading) { Capsule().fill(folder.group.tint).frame(width: max(90 * share, 2)) }
                    .frame(width: 90, height: 6)
            }
            Text(ByteFormat.gigabytes(folder.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                .frame(width: 72, alignment: .trailing)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faint)
        }
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}
