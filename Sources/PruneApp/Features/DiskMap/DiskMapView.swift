import PruneCore
import SwiftUI

struct DiskMapView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var showsAll = false
    private let shownRows = 10

    var body: some View {
        if let opened = state.diskMap?.first(where: { $0.path == state.openedDiskFolder }) {
            DiskFolderView(folder: opened)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    ScreenHeader(title: title, subtitle: subtitle) {
                        if state.diskMap != nil { scanButton }
                    }
                    VStack(alignment: .leading, spacing: 28) {
                        if let folders = state.diskMap { result(folders) } else { start }
                    }
                    .padding(.horizontal, layout.gutter)
                }
                .padding(.bottom, 48)
            }
        }
    }

    private var title: String {
        guard let folders = state.diskMap else { return tr("Disk map", "Jelajah disk") }
        let total = ByteFormat.gigabytes(folders.reduce(0) { $0 + $1.bytes })
        return tr("\(total) in hidden folders", "\(total) di folder tersembunyi")
    }

    private var subtitle: String {
        state.diskMap == nil
            ? tr("Finder does not show these folders, but they can hold a lot.", "Folder ini tidak terlihat di Finder, padahal isinya bisa besar.")
            : tr("Green can be cleaned. Leave blue alone.", "Hijau boleh dibersihkan. Biru sebaiknya dibiarkan.")
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(tr("Prune measures the folders whose names start with a dot, such as .cache and .config, and the app data in Library. It only reads sizes and names, and nothing changes.",
                    "Prune mengukur folder yang namanya diawali titik, seperti .cache dan .config, juga data app di Library. Yang dibaca hanya ukuran dan nama, dan tidak ada yang berubah."))
                .font(.system(size: 15)).lineSpacing(3).foregroundStyle(Theme.dim).frame(maxWidth: 520, alignment: .leading)
            if state.isMappingDisk {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(tr("Measuring folders…", "Mengukur folder…")).foregroundStyle(Theme.dim)
                }
                .frame(height: 38)
            } else {
                ActionButton(title: tr("Measure hidden folders", "Ukur folder tersembunyi"), symbol: "magnifyingglass", prominent: true) {
                    Task { await state.mapDisk() }
                }
            }
        }
    }

    private var scanButton: some View {
        Button { Task { await state.mapDisk() } } label: { Label(tr("Scan again", "Pindai ulang"), systemImage: "arrow.clockwise") }
            .buttonStyle(QuietButtonStyle())
            .disabled(state.isMappingDisk)
    }

    @ViewBuilder private func result(_ folders: [DiskFolder]) -> some View {
        DiskTiles(folders: folders).frame(height: 300)
        legend(folders)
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
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.brand).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .padding(.top, 14)
            }
        }
        Text(tr("Mail, Photos and data that macOS protects for other apps are not counted.", "Mail, Photos, dan data app lain yang dilindungi macOS tidak ikut dihitung."))
            .font(.system(size: 13)).foregroundStyle(Theme.dim)
    }

    private func legend(_ folders: [DiskFolder]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), alignment: .leading) {
            ForEach(DiskGroup.allCases, id: \.self) { group in
                let bytes = folders.filter { $0.group == group }.reduce(0) { $0 + $1.bytes }
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill").font(.system(size: 12)).foregroundStyle(group.tint)
                        Text(group.title).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.ink)
                    }
                    Text(ByteFormat.gigabytes(bytes)).font(.system(size: 13.5)).foregroundStyle(Theme.dim).padding(.leading, 24)
                }
                .lineLimit(1)
            }
        }
    }
}

/// The map itself. Small folders share one last tile, so every tile can be read and clicked.
private struct DiskTiles: View {
    @Environment(AppState.self) private var state
    let folders: [DiskFolder]
    private let gap: CGFloat = 3

    /// As many folders as fit with a readable name in every tile. The others share the last tile,
    /// which may be bigger than the one before it; the cuts still hold.
    private func arrange(in area: CGRect, total: Double) -> (shown: [DiskFolder], rest: Double, tiles: [CGRect]) {
        var count = min(folders.count, 14)
        while true {
            let shown = Array(folders.prefix(count))
            let rest = total - Double(shown.reduce(0) { $0 + $1.bytes })
            let tiles = Treemap.tiles(shown.map { Double($0.bytes) } + (rest > 0 ? [rest] : []), in: area)
            if count <= 1 || tiles.allSatisfy({ $0.width >= 62 && $0.height >= 32 }) { return (shown, rest, tiles) }
            count -= 1
        }
    }

    var body: some View {
        let total = Double(folders.reduce(0) { $0 + $1.bytes })
        GeometryReader { area in
            let (shown, rest, tiles) = arrange(in: CGRect(x: 0, y: 0, width: area.size.width + gap, height: area.size.height + gap), total: total)
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, folder in
                Button { state.openedDiskFolder = folder.path } label: {
                    DiskTile(folder: folder, share: Double(folder.bytes) / total, size: tiles[index].insetSize(gap))
                }
                .buttonStyle(RowStyle())
                .help("~/\(folder.path), \(ByteFormat.gigabytes(folder.bytes))")
                .offset(x: tiles[index].minX, y: tiles[index].minY)
            }
            if rest > 0, let last = tiles.last {
                let size = last.insetSize(gap)
                RoundedRectangle(cornerRadius: 6).fill(Theme.selected)
                    .overlay(alignment: .bottomLeading) {
                        TileLabel(name: tr("Others", "Lainnya"), bytes: Int64(rest), share: rest / total, size: size)
                            .padding(TileLabel.padding(size))
                    }
                    .frame(width: size.width, height: size.height)
                    .offset(x: last.minX, y: last.minY)
            }
        }
    }
}

private extension CGRect {
    func insetSize(_ gap: CGFloat) -> CGSize { CGSize(width: max(width - gap, 1), height: max(height - gap, 1)) }
}

/// Always shows the name. The size and share join when there is room.
private struct TileLabel: View {
    let name: String
    let bytes: Int64
    let share: Double
    let size: CGSize

    private static func isSmall(_ size: CGSize) -> Bool { size.width < 90 || size.height < 58 }
    static func padding(_ size: CGSize) -> CGFloat { isSmall(size) ? 7 : 11 }

    var body: some View {
        let small = Self.isSmall(size)
        VStack(alignment: .leading, spacing: 2) {
            Text(name).font(.system(size: small ? 11 : 13.5, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(size.height > 76 ? 2 : 1).minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
            if size.height > 44 {
                Text(ByteFormat.gigabytes(bytes) + (size.width > 120 ? ", " + share.formatted(.percent.precision(.fractionLength(0)).locale(Language.current.locale)) : ""))
                    .font(.system(size: small ? 11 : 12.5)).foregroundStyle(Theme.ink.opacity(0.75)).lineLimit(1)
            }
        }
    }
}

private struct DiskTile: View {
    let folder: DiskFolder
    let share: Double
    let size: CGSize

    var body: some View {
        let tint = folder.group.tint
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6).fill(tint.opacity(0.2))
            VStack(alignment: .leading, spacing: 0) {
                if size.width > 110, size.height > 84 {
                    Image(systemName: "folder.fill").font(.system(size: 19)).foregroundStyle(tint)
                }
                if size.width > 150, partsThatFit > 0 { parts.padding(.top, 12) }
                Spacer(minLength: 0)
                TileLabel(name: folder.title, bytes: folder.bytes, share: share, size: size)
            }
            .padding(TileLabel.padding(size))
        }
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
    }

    /// The icon and the name take about 96 points, each part 30.
    private var partsThatFit: Int { min(max(Int((size.height - 96) / 30), 0), 4) }

    private var parts: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(folder.parts.prefix(partsThatFit), id: \.name) { part in
                VStack(spacing: 5) {
                    HStack(spacing: 6) {
                        Text(part.name).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(ByteFormat.gigabytes(part.bytes)).fixedSize()
                    }
                    .font(.system(size: 12)).foregroundStyle(Theme.ink.opacity(0.85)).lineLimit(1)
                    GeometryReader { bar in
                        Capsule().fill(.white)
                        Capsule().fill(folder.group.tint).frame(width: max(bar.size.width * Double(part.bytes) / Double(folder.bytes), 2))
                    }
                    .frame(height: 4)
                }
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
                if folder.title != folder.path {
                    Text("~/" + folder.path).font(.system(size: 12.5)).foregroundStyle(Theme.dim).truncationMode(.middle)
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
