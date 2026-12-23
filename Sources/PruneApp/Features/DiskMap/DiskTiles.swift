import AppKit
import PruneCore
import SwiftUI

/// The map itself. Small folders share one last tile, so every tile can be read and clicked.
struct DiskTiles: View {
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

    var body: some View {
        let total = Double(folders.reduce(0) { $0 + $1.bytes })
        GeometryReader { area in
            let (shown, rest, tiles) = arrange(in: CGRect(x: 0, y: 0, width: area.size.width + gap, height: area.size.height + gap), total: total)
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, folder in
                let tile = tiles[index]
                let size = tile.insetSize(gap)
                Button { pick(folder.path) } label: {
                    DiskTile(folder: folder, size: size, isSelected: selected == folder.path)
                }
                .buttonStyle(RowStyle())
                .help("~/\(folder.path), \(ByteFormat.gigabytes(folder.bytes))")
                .offset(x: tile.minX, y: tile.minY)
            }
            if rest > 0, let last = tiles.last {
                let size = last.insetSize(gap)
                OthersTile(bytes: Int64(rest), size: size)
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
    let size: CGSize
    let isSelected: Bool

    private var isSmall: Bool { size.width < 90 || size.height < 70 }

    var body: some View {
        let tint = folder.group.tint
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(tint.opacity(0.18))
            if isSmall {
                Text(folder.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(width: max(size.width - 16, 1), alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Text(folder.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(ByteFormat.gigabytes(folder.bytes))
                            .font(.system(size: 12.5))
                            .foregroundStyle(Theme.dim)
                            .lineLimit(1).fixedSize()
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    NestedParts(folder: folder, tint: tint)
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

/// The parts of one folder, sized by their real bytes.
private struct NestedParts: View {
    let folder: DiskFolder
    let tint: Color
    private let gap: CGFloat = 3

    var body: some View {
        GeometryReader { box in
            let area = CGRect(x: 0, y: 0, width: box.size.width + gap, height: box.size.height + gap)
            let tiles = Treemap.tiles(folder.parts.map { Double($0.bytes) }, in: area)
            ForEach(Array(folder.parts.enumerated()), id: \.offset) { index, part in
                let tile = tiles[index]
                NestedTile(name: part.name, bytes: part.bytes, tint: tint.opacity(index == 0 ? 0.55 : 0.35),
                           size: tile.insetSize(gap))
                    .offset(x: tile.minX, y: tile.minY)
            }
        }
    }
}

/// One part inside a folder block. The label shows only when the tile is big enough to read it.
private struct NestedTile: View {
    let name: String
    let bytes: Int64
    let tint: Color
    let size: CGSize
    private let padding: CGFloat = 6

    var body: some View {
        let room = CGSize(width: max(size.width - padding * 2, 0), height: max(size.height - padding * 2, 0))
        let nameFont = NSFont.systemFont(ofSize: 12, weight: .semibold)
        let sizeFont = NSFont.systemFont(ofSize: 10.5)
        let nameHeight = ceil(nameFont.ascender - nameFont.descender)
        let sizeHeight = ceil(sizeFont.ascender - sizeFont.descender)
        let sizeText = ByteFormat.gigabytes(bytes)
        let sizeWidth = (sizeText as NSString).size(withAttributes: [.font: sizeFont]).width
        let showsName = room.width >= 30 && room.height >= nameHeight
        let showsSize = showsName && room.height >= nameHeight + 2 + sizeHeight && sizeWidth <= room.width
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 6).fill(tint)
            if showsName {
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1).truncationMode(.middle)
                    if showsSize {
                        Text(sizeText)
                            .font(.system(size: 10.5))
                            .foregroundStyle(Theme.ink.opacity(0.7))
                            .lineLimit(1)
                    }
                }
                .frame(width: room.width, height: room.height, alignment: .topLeading)
                .padding(padding)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

/// The small folders that no longer get a block of their own.
private struct OthersTile: View {
    let bytes: Int64
    let size: CGSize

    private var isSmall: Bool { size.width < 90 || size.height < 70 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(Theme.selected)
            if isSmall {
                Text(tr("Others", "Lainnya"))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1).truncationMode(.middle)
                    .frame(width: max(size.width - 16, 1), alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.top, 8)
            } else {
                HStack(spacing: 8) {
                    Text(tr("Others", "Lainnya"))
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Text(ByteFormat.gigabytes(bytes))
                        .font(.system(size: 12.5))
                        .foregroundStyle(Theme.dim)
                        .lineLimit(1).fixedSize()
                }
                .padding(.horizontal, 12)
                .frame(height: 36)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
