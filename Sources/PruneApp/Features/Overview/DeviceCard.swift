import PruneCore
import SwiftUI

/// What this Mac is, at the bottom of Home. Nothing to click.
struct DeviceCard: View {
    @Environment(AppState.self) private var state
    private let columns = 4

    private struct Entry {
        let symbol: String
        let label: String
        let value: String
        var health: DiskHealth?
    }

    var body: some View {
        if let device = state.device {
            let entries = entries(device)
            VStack(alignment: .leading, spacing: 16) {
                Text(tr("This Mac", "Mac ini")).font(.system(size: 19, weight: .bold)).foregroundStyle(Theme.ink)
                Grid(alignment: .topLeading, horizontalSpacing: 20, verticalSpacing: 18) {
                    ForEach(Array(stride(from: 0, to: entries.count, by: columns)), id: \.self) { start in
                        GridRow {
                            ForEach(start..<start + columns, id: \.self) { index in
                                VStack(alignment: .leading, spacing: 4) {
                                    if index < entries.count {
                                        Fact(entries[index].symbol, entries[index].label, entries[index].value)
                                        if let health = entries[index].health { HealthLine(health: health) }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .topLeading)
                            }
                        }
                    }
                }
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.rail, in: RoundedRectangle(cornerRadius: 16))
            .glassEdge(radius: 16)
        }
    }

    /// What macOS does not say is left out.
    private func entries(_ device: DeviceInfo) -> [Entry] {
        [device.model.map { Entry(symbol: "desktopcomputer", label: "Model", value: $0) },
         device.chip.map { Entry(symbol: "cpu", label: tr("Processor", "Prosesor"), value: $0) },
         Entry(symbol: "memorychip", label: tr("Memory", "Memori"), value: ByteFormat.memory(device.memory, digits: 0)),
         Entry(symbol: "gear", label: tr("System", "Sistem"), value: device.system)].compactMap { $0 }
            + state.volumes.map { Entry(symbol: $0.isStartup ? "internaldrive" : "externaldrive", label: $0.name, value: $0.freeOfTotal, health: state.diskHealth[$0.id]) }
    }
}

private struct HealthLine: View {
    let health: DiskHealth

    var body: some View {
        switch health {
        case .good:
            Label(tr("Healthy, says the disk", "Sehat, menurut disknya"), systemImage: "checkmark.circle")
                .font(.system(size: 12.5)).foregroundStyle(Theme.green)
        case .failing:
            Label(tr("The disk says it is failing. Back up now.", "Disknya bilang mau rusak. Cadangkan sekarang."), systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.red)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
