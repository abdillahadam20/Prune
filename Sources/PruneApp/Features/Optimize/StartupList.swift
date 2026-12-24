import AppKit
import PruneCore
import ServiceManagement
import SwiftUI

/// What starts with the Mac. Prune only shows it: switching something off belongs in System Settings.
struct StartupList: View {
    @Environment(AppState.self) private var state
    /// The row whose details are shown.
    @State var opened: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            settingsLink
            VStack(alignment: .leading, spacing: 0) {
                GroupHeader(title: tr("Starts with your Mac", "Ikut menyala bersama Mac"),
                            remark: tr("from the startup folders of macOS", "dari folder startup macOS"))
                if let items = state.startupItems {
                    if items.isEmpty {
                        Text(tr("No app has put anything in the startup folders.", "Tidak ada app yang menaruh sesuatu di folder startup."))
                            .font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                    }
                    ForEach(items) { item in
                        StartupRow(item: item, isOpen: opened == item.id) { opened = opened == item.id ? nil : item.id }
                        Rectangle().fill(Theme.line).frame(height: 1)
                    }
                } else {
                    ProgressView().controlSize(.small).padding(.vertical, 16)
                }
            }
        }
    }

    private var settingsLink: some View {
        HStack(spacing: 20) {
            Text(tr("Switch things off in System Settings. Apps that simply open at login are listed only there, because macOS does not show that list to other apps.",
                    "Matikan lewat Pengaturan Sistem. App yang terbuka sendiri saat login hanya ada di sana, karena macOS tidak menunjukkan daftar itu ke app lain."))
                .font(.system(size: 13)).foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { SMAppService.openSystemSettingsLoginItems() } label: {
                HStack(spacing: 6) {
                    Text(tr("Open System Settings", "Buka Pengaturan Sistem"))
                    Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                }
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
        }
        .padding(16)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct StartupRow: View {
    let item: StartupItem
    let isOpen: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                icon.frame(width: 30, height: 30)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    Text(item.maker ?? item.command).font(.system(size: 12.5)).foregroundStyle(Theme.dim).truncationMode(.middle)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                if item.isOrphan {
                    Text(tr("its program is gone", "programnya sudah tidak ada")).font(.system(size: 12.5)).foregroundStyle(Theme.amber)
                }
                if let isOn = item.isOn { badge(isOn) }
                HStack(spacing: 6) {
                    button("folder", tr("Show in Finder", "Tampilkan di Finder")) {
                        NSWorkspace.shared.activateFileViewerSelecting([item.isOrphan ? item.file : item.app ?? item.program ?? item.file])
                    }
                    button("info.circle", tr("Details", "Rincian"), isOn: isOpen, action: toggle)
                    button("magnifyingglass", tr("Search online", "Cari di internet")) { NSWorkspace.shared.open(item.search) }
                }
            }
            .frame(minHeight: 56)
            if isOpen { details.padding(.leading, 44).padding(.bottom, 16) }
        }
    }

    @ViewBuilder private var icon: some View {
        if let app = item.app {
            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable()
        } else {
            Image(systemName: "gearshape.2").font(.system(size: 14)).foregroundStyle(Theme.dim)
                .frame(width: 30, height: 30).background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func badge(_ isOn: Bool) -> some View {
        let tint = isOn ? Theme.green : Theme.dim
        return Text(isOn ? tr("On", "Aktif") : tr("Off", "Mati")).font(.system(size: 12, weight: .semibold)).foregroundStyle(tint)
            .padding(.horizontal, 9).frame(height: 22)
            .background(tint.opacity(0.13), in: Capsule())
    }

    private func button(_ symbol: String, _ label: String, isOn: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(isOn ? Theme.accent : Theme.ink)
                .frame(width: 32, height: 30)
                .background(isOn ? Theme.accent.opacity(0.12) : Theme.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(isOn ? .clear : Theme.line) }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(label)
        .accessibilityLabel("\(label), \(item.name)")
    }

    private var details: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 18, verticalSpacing: 7) {
            line(tr("Runs", "Menjalankan"), item.command.isEmpty ? tr("not stated", "tidak disebutkan") : item.command)
            line(tr("Signed by", "Ditandatangani"), item.maker ?? tr("nobody, or macOS does not say", "tidak ada, atau macOS tidak memberi tahu"))
            line(tr("Starts", "Menyala"), when)
            line(tr("Set in", "Diatur di"), item.file.path)
        }
        .font(.system(size: 12.5))
    }

    private var when: String {
        guard item.startsRightAway else { return tr("only when something needs it, or on a schedule", "hanya saat dibutuhkan, atau terjadwal") }
        return switch item.kind {
        case .own: tr("when you log in", "saat kamu login")
        case .everyone: tr("when anyone logs in to this Mac", "saat siapa pun login di Mac ini")
        case .system: tr("with the Mac, before anyone logs in", "bersama Mac, sebelum ada yang login")
        }
    }

    private func line(_ name: String, _ value: String) -> some View {
        GridRow {
            Text(name).foregroundStyle(Theme.dim)
            Text(value).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
