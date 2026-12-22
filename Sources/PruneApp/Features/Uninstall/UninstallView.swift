import AppKit
import PruneCore
import SwiftUI

struct UninstallView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: tr("Nothing is ticked for you. Uninstalling also moves the files the app leaves behind.", "Tidak ada yang tercentang otomatis. Uninstall ikut memindahkan sisa file app itu."))
                VStack(alignment: .leading, spacing: 32) {
                    if let apps = state.installed {
                        if apps.contains(where: { $0.blocker == .needsPermission }) { PermissionBanner() }
                        let largest = apps.map(\.bytes).max() ?? 1
                        group(tr("Rarely used", "Jarang dipakai"), remark: tr("largest first", "diurutkan dari yang terbesar"), apps: state.rareApps, largest: largest,
                              empty: tr("No app is known to have gone unused for three months.", "Tidak ada app yang tiga bulan terakhir tanpa tanda pemakaian."))
                        group(tr("Other apps", "App lainnya"), remark: tr("used or installed in the last three months", "dipakai atau dipasang tiga bulan terakhir"), apps: apps.filter { !$0.isRare() }, largest: largest,
                              empty: tr("No other apps.", "Tidak ada app lain."))
                        note
                    } else {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text(tr("Checking apps…", "Memeriksa app…")).foregroundStyle(Theme.dim)
                        }
                    }
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
        .disabled(state.isRunningPlan)
    }

    private var title: String {
        guard let apps = state.installed else { return "Uninstall" }
        let rare = state.rareApps
        if rare.isEmpty { return counted(apps.count, "app", "app") + tr(" installed", " terpasang") }
        return "\(counted(rare.count, "rarely used app", "app jarang dipakai")), \(ByteFormat.gigabytes(rare.reduce(0) { $0 + $1.bytes }))"
    }

    private func group(_ title: String, remark: String, apps: [InstalledApp], largest: Int64, empty: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: apps.isEmpty ? nil : remark)
            if apps.isEmpty {
                Text(empty).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            ForEach(apps, id: \.url) { app in
                InstalledRow(app: app, largest: largest)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "trash").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Apps and their files move to the Trash, so you can still put them back. Apps that come with macOS are not listed.", "App dan sisa filenya dipindah ke Trash, jadi masih bisa dikembalikan. App bawaan macOS tidak ditampilkan."))
                Text(tr("macOS does not always record when an app was opened. Without a record, Prune uses the date its data last changed.", "macOS tidak selalu mencatat kapan app dibuka. Kalau tidak ada, Prune memakai tanggal data app itu terakhir berubah."))
                Text(tr("App data that macOS guards (the Containers folder) is left in place.", "Data app yang dijaga macOS (folder Containers) tidak ikut dipindah."))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13)).foregroundStyle(Theme.dim)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct PermissionBanner: View {
    /// Without a bundle Prune runs inside a terminal, and macOS gives the permission to that terminal.
    private var owner: String { Bundle.main.bundleIdentifier == nil ? tr("the terminal app that runs Prune", "app terminal yang menjalankan Prune") : "Prune" }

    var body: some View {
        HStack(spacing: 20) {
            Text(tr("macOS holds back some apps until you give permission. Turn on \(owner) in Privacy & Security, under App Management, then open it again.",
                    "macOS menahan sebagian app sampai kamu memberi izin. Nyalakan \(owner) di Privasi & Keamanan, bagian Manajemen App, lalu buka ulang."))
                .font(.system(size: 13)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!)
            } label: {
                Text(tr("Open Settings", "Buka Pengaturan")).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brand)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
        }
        .padding(16)
        .background(Theme.amber.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}
