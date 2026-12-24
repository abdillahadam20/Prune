import AppKit
import PruneCore
import ServiceManagement
import SwiftUI

struct OptimizeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var card: Card = .openApps

    private enum Card: Hashable {
        case notInUse, openApps, memory, login
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: subtitle)
                VStack(alignment: .leading, spacing: 32) {
                    ToolCards(cards: cards, selection: $card)
                    content
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
        .disabled(state.isRunningPlan)
        // Nothing counts as unused in the first half hour, and an empty list is a poor start.
        .onAppear { if !state.idleApps.isEmpty { card = .notInUse } }
    }

    private var cards: [ToolCard<Card>] {
        let idle = state.apps.map { _ in "\(state.idleApps.count)" }
        let open = state.apps.map { "\($0.count)" }
        let percent = state.usage.map { usage in
            let value = usage.memoryTotal > 0 ? Double(usage.memoryUsed) / Double(usage.memoryTotal) * 100 : 0
            return "\(Int(value.rounded()))%"
        }
        return [
            ToolCard(id: Card.notInUse, symbol: "moon", title: tr("Not in use", "Lama diam"),
                     note: tr("for 30 minutes or more", "30 menit atau lebih"), value: idle),
            ToolCard(id: Card.openApps, symbol: "macwindow.on.rectangle", title: tr("Open apps", "App terbuka"),
                     note: tr("everything that runs", "semua yang jalan"), value: open),
            ToolCard(id: Card.memory, symbol: "waveform.path.ecg", title: tr("Memory graph", "Grafik memori"),
                     note: chartNote, value: percent),
            ToolCard(id: Card.login, symbol: "power", title: tr("At login", "Saat login"),
                     note: tr("opens with your Mac", "ikut menyala")),
        ]
    }

    private var chartNote: String {
        let length = MemoryChart.window
        if length == 5 * 60 { return tr("last 5 minutes", "5 menit terakhir") }
        if length >= 60, length.truncatingRemainder(dividingBy: 60) == 0 {
            let minutes = Int(length / 60)
            return minutes == 1 ? tr("last minute", "1 menit terakhir") : tr("last \(minutes) minutes", "\(minutes) menit terakhir")
        }
        let seconds = Int(length.rounded())
        return seconds == 1 ? tr("last second", "1 detik terakhir") : tr("last \(seconds) seconds", "\(seconds) detik terakhir")
    }

    @ViewBuilder private var content: some View {
        switch card {
        case .notInUse:
            if let usage = state.usage, let apps = state.apps {
                appCard(usage: usage, apps: apps.filter(state.isIdle),
                        title: tr("Open but not in use", "Terbuka tapi sedang tidak dipakai"),
                        remark: tr("you can open them again any time", "ditutup, bisa dibuka lagi kapan saja"),
                        empty: tr("None yet. Apps you have not used for 30 minutes show up here, counted from when Prune was opened.",
                                  "Belum ada. App yang 30 menit tidak kamu pakai akan muncul di sini, dihitung sejak Prune dibuka."))
            }
        case .openApps:
            if let usage = state.usage, let apps = state.apps {
                appCard(usage: usage, apps: apps,
                        title: tr("Open apps", "App terbuka"), remark: tr("you can open them again any time", "ditutup, bisa dibuka lagi kapan saja"),
                        empty: tr("No apps are open.", "Tidak ada app yang terbuka."))
            }
        case .memory:
            if let usage = state.usage {
                VStack(alignment: .leading, spacing: 32) {
                    Figures(usage: usage)
                    MemoryChart(samples: state.memoryHistory, total: usage.memoryTotal)
                }
            }
        case .login:
            LoginItems()
        }
    }

    private func appCard(usage: SystemUsage, apps: [OpenApp], title: String, remark: String?, empty: String) -> some View {
        let largest = state.apps?.map(\.memory).max() ?? 1
        return SplitView {
            VStack(alignment: .leading, spacing: 32) {
                AppGroup(title: title, remark: remark, apps: apps, largest: largest, empty: empty)
                note
            }
        } right: {
            MemoryAfterQuitting(usage: usage)
        }
    }

    private var problems: [HealthScore.Problem] { state.usage.map { HealthScore($0).problems } ?? [] }

    private var title: String {
        if problems.contains(.swap) { return tr("Memory is full and spilling to disk", "Memori penuh dan meluber ke disk") }
        if problems.contains(.memory) { return tr("Memory is almost full", "Memori hampir penuh") }
        return state.usage == nil ? tr("Optimize", "Optimalkan") : tr("Plenty of memory left", "Memori masih lega")
    }

    private var subtitle: String {
        if problems.contains(.swap) {
            return tr("When memory runs out, macOS parks part of it on the disk (swap), and that slows your Mac down.", "Saat memori habis, macOS menitipkan isinya ke disk (swap), dan itu membuat Mac lambat.")
        }
        return tr("Quitting apps you are not using gives their memory back. Tick the ones to quit.", "Menutup app yang tidak dipakai mengembalikan memorinya. Centang yang mau ditutup.")
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "lock").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Apps are quit normally, the same as Cmd-Q. Most apps ask first when something is not saved.", "App ditutup secara normal, sama seperti Cmd-Q. Kalau ada file belum disimpan, app-nya biasanya bertanya dulu."))
                Text(tr("Servers and databases that an app runs stop with it. A terminal that is running a program cannot be ticked.", "Server atau database yang dijalankan sebuah app ikut berhenti. Terminal yang sedang menjalankan program tidak bisa dicentang."))
                Text(tr("App sizes include what is compressed or in swap, like in Activity Monitor. The plan counts only what is in memory now, because that is what quitting gives back.", "Ukuran app mencakup bagiannya yang dikompres atau ada di swap, sama seperti Activity Monitor. Rencana hanya menghitung yang ada di memori sekarang, karena itu yang kembali saat app ditutup."))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13)).foregroundStyle(Theme.dim)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// What memory use looks like once the ticked apps are quit.
private struct MemoryAfterQuitting: View {
    @Environment(AppState.self) private var state
    let usage: SystemUsage

    var body: some View {
        let ticked = state.appItems.filter(state.isPlanned)
        let tickedBytes = ticked.reduce(0) { $0 + $1.bytes }
        let parked = ticked.reduce(Int64(0)) { if case .app(let app) = $1.target { $0 + app.memory - app.inMemory } else { $0 } }
        let remaining = max(usage.memoryUsed - tickedBytes, 0)
        let used = Double(usage.memoryUsed)
        let total = Double(max(usage.memoryTotal, 1))
        let tickedShare = min(Double(tickedBytes), used)
        let restShare = max(used - tickedShare, 0)
        let freeShare = max(total - used, 0)
        var lines: [SidePanel<EmptyView>.Line] = ticked.prefix(5).map {
            .init(id: $0.name, color: Theme.amber, value: ByteFormat.appMemory($0.bytes))
        }
        let others = ticked.dropFirst(5).reduce(0) { $0 + $1.bytes }
        if others > 0 {
            lines.append(.init(id: tr("Others", "Lainnya"), color: Theme.amber, value: ByteFormat.appMemory(others)))
        }
        let now = tr("now ", "sekarang ") + ByteFormat.memory(usage.memoryUsed, unit: false) + " " + tr("of", "dari") + " "
            + ByteFormat.memory(usage.memoryTotal, digits: 0)
        return SidePanel(
            title: tr("Memory after quitting", "Memori setelah ditutup"),
            headline: (ticked.isEmpty ? "" : "± ") + ByteFormat.memory(remaining) + " " + tr("used", "terpakai"),
            caption: ticked.isEmpty ? now : now + "." + (parked < 100_000_000 ? "" : tr(" Another \(ByteFormat.appMemory(parked)) of these apps is compressed or in swap.", " \(ByteFormat.appMemory(parked)) lagi dari app ini sedang dikompres atau ada di swap.")),
            bar: [(restShare / total, Theme.ink), (tickedShare / total, Theme.amber), (freeShare / total, Theme.track)],
            lines: lines,
            note: tr("Apps are quit normally, so they can ask you to save first.",
                     "Ditutup dengan cara biasa, jadi app bisa meminta kamu menyimpan dulu."))
    }
}

private struct Figures: View {
    @Environment(\.layout) private var layout
    let usage: SystemUsage

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            figure("memorychip", tr("Memory used", "Memori terpakai"),
                   "\(ByteFormat.memory(usage.memoryUsed, unit: false)) \(tr("of", "dari")) \(ByteFormat.memory(usage.memoryTotal, digits: 0))")
            figure("internaldrive", tr("Swap on disk", "Swap di disk"),
                   usage.swapUsed == 0 ? tr("Not used", "Tidak dipakai") : "\(ByteFormat.memory(usage.swapUsed, unit: false)) \(tr("of", "dari")) \(ByteFormat.memory(usage.swapTotal))",
                   alarming: Double(usage.swapUsed) > Double(usage.swapTotal) * 0.85)
            figure("power", layout.isCompact ? tr("To empty swap", "Mengosongkan swap") : tr("How to empty swap", "Cara mengosongkan swap"), layout.isCompact ? tr("Quit apps, or restart", "Tutup app, atau restart") : tr("Quit heavy apps, or restart", "Tutup app berat, atau restart"))
        }
    }

    private func figure(_ symbol: String, _ label: String, _ value: String, alarming: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(label, systemImage: symbol).font(.system(size: 13)).foregroundStyle(Theme.dim)
            Text(value).font(.system(size: layout.isCompact ? 15 : 18, weight: .semibold))
                .foregroundStyle(alarming ? Theme.red : Theme.ink)
        }
        .lineLimit(1).minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

private struct AppGroup: View {
    let title: String
    var remark: String?
    let apps: [OpenApp]
    let largest: Int64
    let empty: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: remark)
            if apps.isEmpty {
                Text(empty).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                    .fixedSize(horizontal: false, vertical: true)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            ForEach(apps, id: \.pid) { app in
                AppRow(app: app, share: Double(app.memory) / Double(max(largest, 1)))
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

private struct AppRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let app: OpenApp
    let share: Double

    var body: some View {
        let item = PlanItem(target: .app(app), bytes: app.inMemory)
        let ticked = state.isPlanned(item)
        Button { state.toggle(item) } label: {
            HStack(spacing: 14) {
                CheckBox(isOn: ticked).opacity(app.program == nil ? 1 : 0.35)
                icon.frame(width: 30, height: 30)
                Text(app.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(state.useDescription(of: app)).font(.system(size: 13)).foregroundStyle(Theme.dim)
                    .frame(width: layout.isCompact ? 176 : 200, alignment: .leading)
                if !layout.isCompact {
                    Capsule().fill(Theme.track)
                        .overlay(alignment: .leading) { Capsule().fill(Theme.ink).frame(width: max(110 * share, 2)) }
                        .frame(width: 110, height: 6)
                }
                Text(ByteFormat.appMemory(app.memory)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 66, alignment: .trailing)
            }
            .lineLimit(1)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .disabled(app.program != nil)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private var icon: some View {
        if let image = NSRunningApplication(processIdentifier: app.pid)?.icon {
            Image(nsImage: image).resizable()
        } else {
            Image(systemName: "app").font(.system(size: 20)).foregroundStyle(Theme.faint)
        }
    }
}

/// macOS does not let one app read or change what another starts at login, so this only leads there.
private struct LoginItems: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Opens when your Mac starts", "Ikut menyala saat Mac dinyalakan"))
            HStack(spacing: 20) {
                Text(tr("macOS does not let other apps read this list. You can see it and turn items off in System Settings.", "macOS tidak mengizinkan app lain membaca daftar ini. Kamu bisa melihat dan mematikannya di Pengaturan Sistem."))
                    .font(.system(size: 14)).foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { SMAppService.openSystemSettingsLoginItems() } label: {
                    HStack(spacing: 6) {
                        Text(tr("Open the list", "Buka daftarnya"))
                        Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.accent)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
            }
            .padding(.vertical, 14)
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }
}
