import PruneCore
import SwiftUI

/// A card for every disk. The chosen one is on the map below.
struct DriveStrip: View {
    @Environment(AppState.self) private var state

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], alignment: .leading, spacing: 10) {
            ForEach(state.volumes) { volume in
                DriveCard(volume: volume, isChosen: state.pickedVolume.map { $0.id == volume.id } ?? volume.isStartup) { state.pick(volume) }
            }
        }
    }
}

private struct DriveCard: View {
    let volume: Volume
    let isChosen: Bool
    let pick: () -> Void

    var body: some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: volume.isStartup ? "internaldrive" : "externaldrive").font(.system(size: 15))
                        .foregroundStyle(isChosen ? Theme.accent : Theme.ink)
                    Text(volume.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                        .lineLimit(1).truncationMode(.middle)
                }
                GeometryReader { box in
                    Capsule().fill(Theme.track).overlay(alignment: .leading) {
                        Capsule().fill(volume.isAlmostFull ? Theme.red : Theme.ink).frame(width: box.size.width * volume.usedShare)
                    }
                }
                .frame(height: 6)
                Text(volume.freeOfTotal).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .padding(.horizontal, 16).padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isChosen ? Theme.accent.opacity(0.08) : Theme.surface, in: RoundedRectangle(cornerRadius: 13))
            .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(isChosen ? Theme.accent : Theme.line, lineWidth: isChosen ? 1.5 : 1) }
            .contentShape(RoundedRectangle(cornerRadius: 13))
        }
        .buttonStyle(RowStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }
}

extension Volume {
    var freeOfTotal: String {
        tr("\(ByteFormat.gigabytes(free)) free of \(ByteFormat.gigabytes(total))", "\(ByteFormat.gigabytes(free)) kosong dari \(ByteFormat.gigabytes(total))")
    }
}
