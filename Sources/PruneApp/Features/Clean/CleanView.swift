import PruneCore
import SwiftUI

struct CleanView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: tr("Only things that are safe to delete show up here. Untick anything you want to keep.", "Hanya yang aman dihapus yang muncul di sini. Hapus centang kalau ada yang masih mau kamu simpan."))
                VStack(alignment: .leading, spacing: 32) {
                    if state.storage == nil {
                        HStack(spacing: 10) {
                            ProgressView().controlSize(.small)
                            Text(tr("Measuring sizes…", "Menghitung ukuran…")).foregroundStyle(Theme.dim)
                        }
                    } else {
                        group(tr("Finished tasks", "Pekerjaan yang sudah selesai"), unit: ("task", "pekerjaan"), items: worktrees,
                              empty: tr("No task is safe to delete yet.", "Belum ada pekerjaan yang aman dihapus."))
                        group(tr("Temporary files", "File sementara"), unit: ("kind", "jenis"), items: caches, empty: tr("No temporary files can be deleted right now.", "Tidak ada file sementara yang bisa dihapus sekarang."))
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
        guard let bytes = state.cleanable else { return tr("Clean", "Bersihkan") }
        return bytes == 0 ? tr("All clean", "Sudah bersih") : tr("\(ByteFormat.gigabytes(bytes)) can be freed", "\(ByteFormat.gigabytes(bytes)) bisa dibebaskan")
    }

    private var worktrees: [PlanItem] { state.cleanItems.filter(\.isWorktree) }
    private var caches: [PlanItem] { state.cleanItems.filter(\.isCache) }

    private func group(_ title: String, unit: (String, String), items: [PlanItem], empty: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: items.isEmpty ? nil : "\(counted(items.count, unit.0, unit.1)), \(ByteFormat.gigabytes(items.total))")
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
                Text(tr("Tasks that are in use, have uncommitted files, or hold local files such as .env never show up here.", "Pekerjaan yang sedang dipakai, punya file belum disimpan, atau punya file lokal seperti .env tidak pernah muncul di sini."))
                Text(tr("Temporary files of open apps and of macOS are skipped. Quit an app to include its files.", "File sementara milik app yang sedang terbuka dan milik macOS dilewati. Tutup app-nya kalau mau ikut dibersihkan."))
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
                    if !layout.isCompact { effect(work.isMergedOnGitHub ? tr("Deletes the copy, keeps the branch", "Salinan dihapus, branch disimpan")
                        : tr("Deletes the copy and its branch", "Salinan dan branch-nya dihapus")).frame(width: 230, alignment: .leading) }
                case .cache(let kind):
                    Image(systemName: "folder.fill").font(.system(size: 18)).foregroundStyle(Theme.green).frame(width: 32)
                    label(item.name, "~/" + kind.path)
                    if !layout.isCompact {
                        effect(tr("Rebuilt automatically", "Dibuat ulang otomatis")).frame(width: 150, alignment: .leading)
                        Capsule().fill(Theme.track)
                            .overlay(alignment: .leading) { Capsule().fill(Theme.green).frame(width: max(70 * share, 2)) }
                            .frame(width: 70, height: 6)
                    }
                case .app, .uninstall, .task, .folder:
                    EmptyView()
                }
                Text(ByteFormat.gigabytes(item.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 72, alignment: .trailing)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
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
