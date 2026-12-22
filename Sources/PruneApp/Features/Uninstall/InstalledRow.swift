import AppKit
import PruneCore
import SwiftUI

struct InstalledRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let app: InstalledApp
    let largest: Int64

    var body: some View {
        let item = PlanItem(target: .uninstall(app), bytes: app.bytes)
        let ticked = app.blocker == nil && state.isPlanned(item)
        HStack(spacing: 14) {
            Button { state.toggle(item) } label: {
                HStack(spacing: 14) {
                    CheckBox(isOn: ticked).opacity(app.blocker == nil ? 1 : 0.35)
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable().frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(app.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                        Text(app.signOfUse).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(ReadableRow())
            .disabled(app.blocker != nil)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
            if let blocker = app.blocker {
                BlockerHint(app: app, blocker: blocker).frame(width: layout.isCompact ? 132 : 170, alignment: .leading)
            } else if !layout.isCompact {
                sizes.frame(width: 170, alignment: .leading)
            }
            Text(ByteFormat.gigabytes(app.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                .frame(width: 62, alignment: .trailing)
        }
        .lineLimit(1)
        .frame(height: 62)
    }

    private var sizes: some View {
        let scale = 150 / Double(max(largest, 1))
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 2) {
                Capsule().fill(Theme.violet).frame(width: max(Double(app.appBytes) * scale, 2))
                Capsule().fill(Theme.violet.opacity(0.4)).frame(width: max(Double(app.leftoverBytes) * scale, 2))
            }
            .frame(width: 154, height: 6, alignment: .leading)
            .background(Theme.track, in: Capsule())
            Text("app \(ByteFormat.gigabytes(app.appBytes)), sisa file \(ByteFormat.gigabytes(app.leftoverBytes))")
                .font(.system(size: 12)).foregroundStyle(Theme.dim).minimumScaleFactor(0.85)
        }
    }
}

/// Unlike `.plain`, keeps the text readable when the row cannot be ticked.
private struct ReadableRow: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
}

/// Why the row cannot be ticked, and the way that does work.
private struct BlockerHint: View {
    let app: InstalledApp
    let blocker: InstalledApp.Blocker

    var body: some View {
        switch blocker {
        case .running: Text("masih berjalan").font(.system(size: 13)).foregroundStyle(Theme.dim)
        case .needsPermission: Text("butuh izin macOS").font(.system(size: 13)).foregroundStyle(Theme.dim)
        case .homebrew(let cask):
            let command = "brew uninstall --cask \(cask)"
            link("Salin perintah brew", help: command) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
            }
        case .systemExtension, .needsAdmin:
            link("Hapus lewat Finder", help: "Menampilkan app ini di Finder") { NSWorkspace.shared.activateFileViewerSelecting([app.url]) }
        }
    }

    private func link(_ title: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brand).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

extension InstalledApp {
    /// Says what the date stands for, because macOS records openings for only some apps.
    var signOfUse: String {
        guard let lastSign, let evidence else { return "tidak ada catatan pemakaian" }
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = Locale(identifier: "id_ID")
        let isToday = Calendar.current.isDateInToday(lastSign)
        let ago = isToday ? "hari ini" : formatter.localizedString(for: lastSign, relativeTo: Date()).replacingOccurrences(of: "yang lalu", with: "lalu")
        switch evidence {
        case .opened: return "dibuka \(ago)"
        case .dataChanged: return "datanya berubah \(ago)"
        case .installed: return "dipasang \(ago)"
        }
    }
}
