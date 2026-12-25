import AppKit
import PruneCore
import SwiftUI

struct UninstallView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var part: Part = .rare
    @State private var order: InstalledAppOrder = .size
    @State private var didPickInitial = false
    /// The one app whose own button was clicked. The rest of the plan stays out of it.
    @State private var asked: PlanItem?

    private enum Part: Hashable {
        case rare, all, largest
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: title, subtitle: tr("Nothing is ticked for you. Uninstalling also moves the files the app leaves behind.", "Tidak ada yang tercentang otomatis. Uninstall ikut memindahkan sisa file app itu."))
                VStack(alignment: .leading, spacing: 24) {
                    if let apps = state.installed {
                        ToolCards(cards: cards(apps), selection: $part)
                        if apps.contains(where: { $0.blocker == .needsPermission }) { PermissionBanner() }
                        SplitView {
                            left(apps)
                        } right: {
                            panel
                        }
                    } else {
                        measuring
                    }
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
            // Not on the ScrollView: that would stop the scrolling too.
            .disabled(state.isRunningPlan)
        }
        .sheet(item: $asked) { item in
            PlanQuestion(items: [item]) { items, way in Task { await state.runPlan(items, way) } }
        }
        .onChange(of: part) { order = part == .all ? .name : .size }
        .onAppear { pickInitial() }
        .onChange(of: state.installed) { _, apps in
            guard apps != nil else { return }
            pickInitial()
            if part == .rare, state.rareApps.isEmpty { part = .all }
        }
    }

    private var title: String {
        guard let apps = state.installed else { return "Uninstall" }
        let rare = state.rareApps
        if rare.isEmpty { return counted(apps.count, "app", "app") + tr(" installed", " terpasang") }
        return "\(counted(rare.count, "rarely used app", "app jarang dipakai")), \(ByteFormat.gigabytes(rare.reduce(0) { $0 + $1.bytes }))"
    }

    private var measuring: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(tr("Checking apps…", "Memeriksa app…")).foregroundStyle(Theme.dim)
        }
    }

    private func pickInitial() {
        guard !didPickInitial, state.installed != nil else { return }
        didPickInitial = true
        if state.rareApps.isEmpty { part = .all }
    }

    private func cards(_ apps: [InstalledApp]) -> [ToolCard<Part>] {
        let rare = state.rareApps
        let largest = apps.max { $0.bytes < $1.bytes }
        return [
            ToolCard(id: .rare, symbol: "hourglass", title: tr("Rarely used", "Jarang dipakai"),
                     note: tr("for 3 months or more", "3 bulan atau lebih"),
                     value: "\(rare.count)", isEnabled: !rare.isEmpty),
            ToolCard(id: .all, symbol: "square.grid.2x2", title: tr("All apps", "Semua app"),
                     note: ByteFormat.gigabytes(apps.reduce(0) { $0 + $1.bytes }), value: "\(apps.count)", isEnabled: !apps.isEmpty),
            ToolCard(id: .largest, symbol: "chart.bar.xaxis", title: tr("Largest", "Terbesar"),
                     note: largest?.name ?? "", value: largest.map { ByteFormat.gigabytes($0.bytes) },
                     isEnabled: largest != nil),
        ]
    }

    private func shownApps(_ apps: [InstalledApp]) -> [InstalledApp] {
        order.sorted(part == .rare ? apps.filter { $0.isRare() } : apps)
    }

    private var listTitle: String {
        switch part {
        case .rare: tr("Rarely used", "Jarang dipakai")
        case .all: tr("All apps", "Semua app")
        case .largest: tr("Largest", "Terbesar")
        }
    }

    private var listRemark: String {
        switch order {
        case .size: tr("largest first", "diurutkan dari yang terbesar")
        case .name: tr("by name", "urut nama")
        case .installed: tr("newest first", "yang terbaru dulu")
        }
    }

    private var emptyText: String {
        switch part {
        case .rare: tr("No app is known to have gone unused for three months.", "Tidak ada app yang tiga bulan terakhir tanpa tanda pemakaian.")
        case .all, .largest: tr("No apps found.", "Tidak ada app.")
        }
    }

    private func left(_ apps: [InstalledApp]) -> some View {
        let shown = shownApps(apps)
        let largest = apps.map(\.bytes).max() ?? 1
        return VStack(alignment: .leading, spacing: 32) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text(tr("Sort by", "Urutkan")).font(.system(size: 13)).foregroundStyle(Theme.dim)
                    SegmentSwitch(label: tr("Sort by", "Urutkan"), options: [
                        (value: InstalledAppOrder.size, name: tr("Size", "Ukuran")), (value: .name, name: tr("Name", "Nama")),
                        (value: .installed, name: tr("Installed", "Tanggal pasang")),
                    ], selection: order) { order = $0 }
                    .frame(width: 330)
                }
                .padding(.bottom, 18)
                GroupHeader(title: listTitle, remark: listRemark)
                if shown.isEmpty {
                    Text(emptyText).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                ForEach(shown, id: \.url) { app in
                    InstalledRow(app: app, largest: largest, showsInstallDate: order == .installed) { asked = PlanItem(target: .uninstall(app), bytes: app.bytes) }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
            note
        }
    }

    private func violet(_ index: Int, of count: Int) -> Color {
        guard count > 1 else { return Theme.violet }
        return Theme.violet.opacity(1 - 0.65 * Double(index) / Double(count - 1))
    }

    private var panel: some View {
        let ticked = state.uninstallItems.filter(state.isPlanned)
        let total = ticked.total
        let hasHomebrew = ticked.contains(where: \.isDeletedByHomebrew)
        let names = ticked.map(\.name).joined(separator: ", ")
        let bar: [(share: Double, color: Color)] = ticked.enumerated().map { index, item in
            (Double(item.bytes), violet(index, of: ticked.count))
        }
        var lines: [SidePanel<EmptyView>.Line] = ticked.prefix(5).enumerated().map { index, item in
            .init(id: item.name, color: violet(index, of: ticked.count), value: ByteFormat.gigabytes(item.bytes))
        }
        if ticked.count > 5 {
            let rest = ticked.dropFirst(5).reduce(Int64(0)) { $0 + $1.bytes }
            lines.append(.init(id: tr("Others", "Lainnya"), color: Theme.violet.opacity(0.2), value: ByteFormat.gigabytes(rest)))
        }
        return SidePanel(
            title: hasHomebrew ? tr("What you picked", "Yang kamu pilih") : tr("Moves to the Trash", "Pindah ke Trash"),
            headline: ByteFormat.gigabytes(total),
            caption: ticked.isEmpty ? tr("Nothing ticked yet", "Belum ada yang dicentang") : names,
            bar: bar,
            lines: lines,
            note: hasHomebrew ? tr("Homebrew deletes its apps for good. Everything else goes to the Trash.", "App dari Homebrew dihapus permanen. Sisanya masuk Trash.") : tr("You can put them back until you empty the Trash.",
                     "Masih bisa dikembalikan selama Trash belum dikosongkan."))
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "trash").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Apps and their files move to the Trash, so you can still put them back. Apps from Homebrew are deleted by Homebrew, and only their files go to the Trash. Apps that come with macOS are not listed.", "App dan sisa filenya dipindah ke Trash, jadi masih bisa dikembalikan. App dari Homebrew dihapus oleh Homebrew, cuma sisa filenya yang masuk Trash. App bawaan macOS tidak ditampilkan."))
                Text(tr("macOS does not always record when an app was opened. Without a record, Prune uses the date its data last changed.", "macOS tidak selalu mencatat kapan app dibuka. Kalau tidak ada, Prune memakai tanggal data app itu terakhir berubah."))
                if order == .installed {
                    Text(tr("The date is when the app came into its folder. For an app that updates itself, that can be its last update.", "Tanggalnya adalah saat app masuk ke foldernya. Untuk app yang memperbarui diri sendiri, itu bisa jadi tanggal pembaruan terakhirnya."))
                }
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

/// Where macOS lets the user decide which apps may change or remove other apps.
@MainActor func openAppManagement() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!)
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
            Button(action: openAppManagement) {
                Text(tr("Open Settings", "Buka Pengaturan")).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
        }
        .padding(16)
        .background(Theme.amber.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))
    }
}
