import AppKit
import PruneCore
import ServiceManagement
import SwiftUI

struct OptimizeView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: subtitle)
                VStack(alignment: .leading, spacing: 32) {
                    if let usage = state.usage {
                        Figures(usage: usage)
                        MemoryChart(samples: state.memoryHistory, total: usage.memoryTotal)
                    }
                    if let apps = state.apps {
                        let idle = apps.filter(state.isIdle)
                        let others = apps.filter { !state.isIdle($0) }
                        let largest = apps.map(\.memory).max() ?? 1
                        AppGroup(title: "Terbuka tapi sedang tidak dipakai", remark: "ditutup, bisa dibuka lagi kapan saja",
                                 apps: idle, largest: largest,
                                 empty: "Belum ada. App yang 30 menit tidak kamu pakai akan muncul di sini, dihitung sejak Prune dibuka.")
                        AppGroup(title: "App lain yang terbuka", apps: others, largest: largest, empty: "Tidak ada app lain yang terbuka.")
                    }
                    LoginItems()
                    note
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
        .disabled(state.isRunningPlan)
    }

    private var problems: [HealthScore.Problem] { state.usage.map { HealthScore($0).problems } ?? [] }

    private var title: String {
        if problems.contains(.swap) { return "Memori penuh dan meluber ke disk" }
        if problems.contains(.memory) { return "Memori hampir penuh" }
        return state.usage == nil ? "Optimalkan" : "Memori masih lega"
    }

    private var subtitle: String {
        if problems.contains(.swap) {
            return "Saat memori habis, macOS menitipkan isinya ke disk (swap), dan itu membuat Mac lambat."
        }
        return "Menutup app yang tidak dipakai mengembalikan memorinya. Centang yang mau ditutup."
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "lock").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text("App ditutup secara normal, sama seperti Cmd-Q. Kalau ada file belum disimpan, app-nya biasanya bertanya dulu.")
                Text("Server atau database yang dijalankan sebuah app ikut berhenti. Terminal yang sedang menjalankan program tidak bisa dicentang.")
                Text("Ukuran app mencakup bagiannya yang ada di swap, jadi jumlahnya bisa melebihi memori Mac kamu.")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13)).foregroundStyle(Theme.dim)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct Figures: View {
    @Environment(\.layout) private var layout
    let usage: SystemUsage

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            figure("memorychip", "Memori terpakai",
                   "\(ByteFormat.memory(usage.memoryUsed, unit: false)) dari \(ByteFormat.memory(usage.memoryTotal, digits: 0))")
            figure("internaldrive", "Swap di disk",
                   usage.swapUsed == 0 ? "Tidak dipakai" : "\(ByteFormat.memory(usage.swapUsed, unit: false)) dari \(ByteFormat.memory(usage.swapTotal))",
                   alarming: Double(usage.swapUsed) > Double(usage.swapTotal) * 0.85)
            figure("power", layout.isCompact ? "Mengosongkan swap" : "Cara mengosongkan swap", layout.isCompact ? "Tutup app, atau restart" : "Tutup app berat, atau restart")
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
        let item = PlanItem(target: .app(app), bytes: app.memory)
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
        .buttonStyle(.plain)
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
            GroupHeader(title: "Ikut menyala saat Mac dinyalakan")
            HStack(spacing: 20) {
                Text("macOS tidak mengizinkan app lain membaca daftar ini. Kamu bisa melihat dan mematikannya di Pengaturan Sistem.")
                    .font(.system(size: 14)).foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button { SMAppService.openSystemSettingsLoginItems() } label: {
                    HStack(spacing: 6) {
                        Text("Buka daftarnya")
                        Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brand)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(.vertical, 14)
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }
}
