import AppKit
import PruneCore
import SwiftUI

/// The map itself. Small folders share one last tile, so every tile can be read and clicked.
struct DiskTiles: View {
    @Environment(AppState.self) private var state
    let folders: [DiskFolder]
    let selected: String?
    let pick: (String) -> Void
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

    /// Apps name their folder after themselves or after their bundle id.
    private var appsByFolderName: [String: URL] {
        var found: [String: URL] = [:]
        for app in state.installed ?? [] {
            found[app.name.lowercased()] = app.url
            found[app.bundleID.lowercased()] = app.url
        }
        return found
    }

    var body: some View {
        let total = Double(folders.reduce(0) { $0 + $1.bytes })
        let apps = appsByFolderName
        GeometryReader { area in
            let (shown, rest, tiles) = arrange(in: CGRect(x: 0, y: 0, width: area.size.width + gap, height: area.size.height + gap), total: total)
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, folder in
                let tile = tiles[index]
                let size = tile.insetSize(gap)
                Button { pick(folder.path) } label: {
                    DiskTile(folder: folder, apps: apps, size: size, isSelected: selected == folder.path)
                }
                .buttonStyle(RowStyle())
                .help("\(state.mapPath(folder.path)), \(ByteFormat.gigabytes(folder.bytes))")
                .offset(x: tile.minX, y: tile.minY)
            }
            if rest > 0, let last = tiles.last {
                let size = last.insetSize(gap)
                OthersTile(folders: Array(folders.dropFirst(shown.count)), bytes: Int64(rest), size: size)
                    .offset(x: last.minX, y: last.minY)
            }
        }
    }
}

private extension CGRect {
    func insetSize(_ gap: CGFloat) -> CGSize { CGSize(width: max(width - gap, 1), height: max(height - gap, 1)) }
}

/// A folder block: its name and size at the top, its parts as a smaller map inside.
private struct DiskTile: View {
    let folder: DiskFolder
    let apps: [String: URL]
    let size: CGSize
    let isSelected: Bool

    private var isSmall: Bool { size.width < 90 || size.height < 70 }

    var body: some View {
        let tint = folder.group.tint
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(tint.opacity(0.18))
            if isSmall {
                BlockLabel(name: folder.title, bytes: folder.bytes, symbol: folder.group.symbol, size: size)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    TileHeader(title: folder.title, bytes: folder.bytes)
                    NestedParts(folder: folder, apps: apps, tint: tint)
                        .padding(.horizontal, 8)
                        .padding(.bottom, 8)
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .overlay {
            if isSelected {
                RoundedRectangle(cornerRadius: 11).strokeBorder(tint, lineWidth: 2.5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 11))
    }
}

/// The name with its size at the right. A narrow block keeps the name and drops the size.
private struct TileHeader: View {
    let title: String
    let bytes: Int64

    var body: some View {
        let name = Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                name.fixedSize()
                Spacer(minLength: 0)
                Text(ByteFormat.gigabytes(bytes)).font(.system(size: 12.5)).foregroundStyle(Theme.dim).fixedSize()
            }
            name.truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
        }
        .lineLimit(1)
        .padding(.horizontal, 12)
        .frame(height: 36)
    }
}

/// The parts of one folder, sized by their real bytes. Those too small to read share the last block.
private struct NestedParts: View {
    let folder: DiskFolder
    let apps: [String: URL]
    let tint: Color
    private let gap: CGFloat = 3

    private func arrange(in area: CGRect) -> (shown: [DiskFolder.Part], rest: Int64, tiles: [CGRect]) {
        let total = folder.parts.reduce(0) { $0 + $1.bytes }
        var count = min(folder.parts.count, 12)
        while true {
            let shown = Array(folder.parts.prefix(count))
            var rest = total - shown.reduce(0) { $0 + $1.bytes }
            // A sliver says nothing. The panel and the folder's own page still list everything.
            if Double(rest) < Double(total) * 0.015 { rest = 0 }
            let tiles = Treemap.tiles(shown.map { Double($0.bytes) } + (rest > 0 ? [Double(rest)] : []), in: area)
            if count <= 1 || tiles.allSatisfy({ $0.width >= 40 && $0.height >= 26 }) { return (shown, rest, tiles) }
            count -= 1
        }
    }

    var body: some View {
        GeometryReader { box in
            let area = CGRect(x: 0, y: 0, width: box.size.width + gap, height: box.size.height + gap)
            let (shown, rest, tiles) = arrange(in: area)
            ForEach(Array(shown.enumerated()), id: \.offset) { index, part in
                let size = tiles[index].insetSize(gap)
                RoundedRectangle(cornerRadius: 6).fill(tint.opacity(index == 0 ? 0.55 : 0.35))
                    .overlay {
                        BlockLabel(name: part.name, bytes: part.bytes, symbol: folder.group.symbol,
                                   icon: apps[part.name.lowercased()].map { NSWorkspace.shared.icon(forFile: $0.path) }, size: size)
                    }
                    .frame(width: size.width, height: size.height)
                    .offset(x: tiles[index].minX, y: tiles[index].minY)
            }
            if rest > 0, let last = tiles.last {
                let size = last.insetSize(gap)
                RoundedRectangle(cornerRadius: 6).fill(tint.opacity(0.22))
                    .overlay {
                        BlockLabel(name: "+\(folder.parts.count - shown.count)", bytes: rest, symbol: "ellipsis", size: size)
                    }
                    .frame(width: size.width, height: size.height)
                    .offset(x: last.minX, y: last.minY)
            }
        }
    }
}

/// The small folders that no longer get a block of their own.
private struct OthersTile: View {
    let folders: [DiskFolder]
    let bytes: Int64
    let size: CGSize

    var body: some View {
        let name = tr("Others", "Lainnya")
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(Theme.selected)
            if size.width < 120 || size.height < 90 {
                BlockLabel(name: name, bytes: bytes, symbol: "folder", size: size)
            } else {
                let room = max(Int((size.height - 44) / 22), 1)
                let shown = folders.count > room ? max(room - 1, 1) : folders.count
                VStack(alignment: .leading, spacing: 0) {
                    TileHeader(title: name, bytes: bytes)
                    ForEach(folders.prefix(shown)) { folder in
                        HStack(spacing: 7) {
                            RoundedRectangle(cornerRadius: 2).fill(folder.group.tint).frame(width: 8, height: 8)
                            Text(folder.title).foregroundStyle(Theme.ink).truncationMode(.middle)
                            Spacer(minLength: 4)
                            if size.width >= 170 { Text(ByteFormat.gigabytes(folder.bytes)).foregroundStyle(Theme.dim).fixedSize() }
                        }
                        .padding(.leading, 12).frame(height: 22)
                    }
                    if folders.count > shown {
                        Text("+\(folders.count - shown) " + tr("more", "lainnya")).foregroundStyle(Theme.dim).padding(.leading, 12).frame(height: 22)
                    }
                }
                .font(.system(size: 12)).lineLimit(1)
                .padding(.trailing, 6)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
