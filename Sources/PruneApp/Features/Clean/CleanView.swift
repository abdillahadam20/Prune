import PruneCore
import SwiftUI

struct CleanView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: "Hanya yang aman dihapus yang muncul di sini. Hapus centang kalau ada yang masih mau kamu simpan.")
                VStack(alignment: .leading, spacing: 32) {
                    if state.storage == nil {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text("Menghitung ukuran…").foregroundStyle(Theme.dim)
                        }
                    } else {
                        group("Pekerjaan yang sudah selesai", unit: "pekerjaan", items: worktrees,
                              empty: "Belum ada pekerjaan yang aman dihapus.")
                        group("File sementara", unit: "jenis", items: caches, empty: "Tidak ada file sementara yang bisa dihapus sekarang.")
                        note
                    }
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
        .disabled(state.isRunningPlan)
    }

    private var title: String {
        guard let bytes = state.cleanable else { return "Bersihkan" }
        return bytes == 0 ? "Sudah bersih" : "\(ByteFormat.gigabytes(bytes)) bisa dibebaskan"
    }

    private var worktrees: [PlanItem] { state.cleanItems.filter { if case .worktree = $0.target { true } else { false } } }
    private var caches: [PlanItem] { state.cleanItems.filter { if case .cache = $0.target { true } else { false } } }

    private func group(_ title: String, unit: String, items: [PlanItem], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                if !items.isEmpty {
                    Text("\(items.count) \(unit), \(ByteFormat.gigabytes(items.reduce(0) { $0 + $1.bytes }))")
                        .font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
            }
            .padding(.bottom, 10)
            Rectangle().fill(Theme.ink.opacity(0.85)).frame(height: 1.5)
            if items.isEmpty {
                Text(empty).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            let largest = items.map(\.bytes).max() ?? 1
            ForEach(items) { item in
                CleanRow(item: item, share: Double(item.bytes) / Double(max(largest, 1)))
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "lock").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text("Pekerjaan yang sedang dipakai, punya file belum disimpan, atau punya file lokal seperti .env tidak pernah muncul di sini.")
                Text("File sementara milik app yang sedang terbuka dan milik macOS dilewati. Tutup app-nya kalau mau ikut dibersihkan.")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13)).foregroundStyle(Theme.dim)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct CleanRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let item: PlanItem
    let share: Double

    var body: some View {
        let ticked = state.isPlanned(item)
        Button { state.toggle(item) } label: {
            HStack(spacing: 14) {
                CheckBox(isOn: ticked)
                switch item.target {
                case .worktree(let work):
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.green)
                        .frame(width: 32, height: 32)
                        .background(Theme.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    label(item.name, work.subtitle(short: layout.isCompact))
                    if !layout.isCompact { effect("Salinan dan branch-nya dihapus").frame(width: 220, alignment: .leading) }
                case .cache(let kind):
                    Image(systemName: "folder.fill").font(.system(size: 18)).foregroundStyle(Theme.green).frame(width: 32)
                    label(item.name, "~/" + kind.path)
                    if !layout.isCompact {
                        effect("Dibuat ulang otomatis").frame(width: 150, alignment: .leading)
                        Capsule().fill(Theme.track)
                            .overlay(alignment: .leading) { Capsule().fill(Theme.green).frame(width: max(70 * share, 2)) }
                            .frame(width: 70, height: 6)
                    }
                }
                Text(ByteFormat.gigabytes(item.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 72, alignment: .trailing)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
    }

    private func label(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
            Text(detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func effect(_ text: String) -> some View {
        Text(text).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
    }
}
