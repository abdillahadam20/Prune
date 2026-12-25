import AppKit
import PruneCore
import SwiftUI

struct InstalledRow: View {
    @Environment(AppState.self) private var state
    let app: InstalledApp
    let largest: Int64
    var showsInstallDate = false
    /// Asks first, about this app alone.
    let onUninstall: () -> Void

    var body: some View {
        let item = PlanItem(target: .uninstall(app), bytes: app.bytes)
        let ticked = app.blocker == nil && state.isPlanned(item)
        GeometryReader { box in
            let showsSizes = box.size.width >= 760
            HStack(spacing: 14) {
                Button { state.toggle(item) } label: {
                    HStack(spacing: 14) {
                        CheckBox(isOn: ticked).opacity(app.blocker == nil ? 1 : 0.35)
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable().frame(width: 36, height: 36)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(app.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                            Text(remark).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle(fadesWhenDisabled: false))
                .disabled(app.blocker != nil)
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
                if let blocker = app.blocker {
                    BlockerHint(blocker: blocker).frame(width: 170, alignment: .leading)
                } else if showsSizes {
                    sizes.frame(width: 170, alignment: .leading)
                }
                Text(ByteFormat.gigabytes(app.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 62, alignment: .trailing)
                if app.blocker == .needsPermission {
                    // As wide as the other button, so the sizes stay in line.
                    Button(action: openAppManagement) { Text("Uninstall").hidden().overlay { Text(tr("Allow", "Beri izin")) } }.buttonStyle(QuietButtonStyle())
                        .accessibilityLabel(tr("Allow Prune to uninstall \(app.name)", "Izinkan Prune meng-uninstall \(app.name)"))
                } else {
                    Button("Uninstall", action: onUninstall).buttonStyle(QuietButtonStyle())
                        .disabled(app.blocker != nil || !state.canRunPlan)
                        .accessibilityLabel("Uninstall \(app.name)")
                }
            }
            .lineLimit(1)
            .frame(width: box.size.width, height: 62, alignment: .leading)
        }
        .frame(height: 62)
    }

    private var remark: String {
        var parts = [showsInstallDate ? installed : app.signOfUse]
        if app.isRunning { parts.append(tr("still open", "masih terbuka")) }
        if app.cask != nil { parts.append(tr("from Homebrew", "dari Homebrew")) }
        if app.asksPassword { parts.append(tr("asks for your password", "minta password")) }
        return parts.joined(separator: ", ")
    }

    private var installed: String {
        guard let date = app.installedAt else { return tr("no install date", "tanggal pasang tidak ada") }
        return tr("installed ", "dipasang ") + date.formatted(.dateTime.day().month(.abbreviated).year().locale(Language.current.locale))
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
            Text(tr("app \(ByteFormat.gigabytes(app.appBytes)), files \(ByteFormat.gigabytes(app.leftoverBytes))",
                    "app \(ByteFormat.gigabytes(app.appBytes)), sisa file \(ByteFormat.gigabytes(app.leftoverBytes))"))
                .font(.system(size: 12)).foregroundStyle(Theme.dim).minimumScaleFactor(0.85)
        }
    }
}

/// Why the row cannot be ticked, and the way that does work.
private struct BlockerHint: View {
    let blocker: InstalledApp.Blocker

    var body: some View {
        switch blocker {
        case .needsPermission: Text(tr("needs permission", "butuh izin macOS")).font(.system(size: 13)).foregroundStyle(Theme.dim)
        case .homebrew(let cask):
            let command = cask.command
            link(tr("Copy brew command", "Salin perintah brew"), help: command) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(command, forType: .string)
            }
        }
    }

    private func link(_ title: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(help)
    }
}

extension InstalledApp {
    /// Says what the date stands for, because macOS records openings for only some apps.
    var signOfUse: String {
        guard let lastSign, let evidence else { return tr("no record of use", "tidak ada catatan pemakaian") }
        let when = Calendar.current.isDateInToday(lastSign) ? tr("today", "hari ini") : ago(lastSign)
        switch evidence {
        case .opened: return tr("opened \(when)", "dibuka \(when)")
        case .dataChanged: return tr("data changed \(when)", "datanya berubah \(when)")
        case .installed: return tr("installed \(when)", "dipasang \(when)")
        }
    }
}
