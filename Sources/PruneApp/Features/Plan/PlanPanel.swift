import PruneCore
import SwiftUI

struct PlanPanel: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var isConfirming = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let results = state.planResults {
                ResultList(results: results)
            } else {
                planned
            }
            button.padding(.top, 16)
            Text("Kamu konfirmasi dulu sebelum ada yang dihapus.")
                .font(.system(size: 12)).foregroundStyle(Theme.dim)
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .padding(.top, 14)
        }
        .padding(.horizontal, layout.planPadding)
        .padding(.top, 60)
        .padding(.bottom, 32)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.paper)
        .alert("Hapus \(ByteFormat.gigabytes(total))?", isPresented: $isConfirming) {
            Button("Hapus sekarang", role: .destructive) { Task { await state.runPlan() } }
            Button("Batal", role: .cancel) {}
        } message: {
            Text(summary)
        }
    }

    private var items: [PlanItem] { state.planItems }
    private var total: Int64 { items.reduce(0) { $0 + $1.bytes } }
    private var worktrees: [PlanItem] { items.filter { if case .worktree = $0.target { true } else { false } } }
    private var caches: [PlanItem] { items.filter { if case .cache = $0.target { true } else { false } } }

    private var summary: String {
        var parts: [String] = []
        if !worktrees.isEmpty { parts.append("\(worktrees.count) pekerjaan selesai: " + worktrees.map(\.name).joined(separator: ", ") + ".") }
        if !caches.isEmpty { parts.append("File sementara: " + caches.map(\.name).joined(separator: ", ") + ".") }
        parts.append("Yang dihapus tidak masuk ke Trash dan tidak bisa dikembalikan.")
        return parts.joined(separator: "\n\n")
    }

    @ViewBuilder private var planned: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rencana").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(items.isEmpty ? "0 GB" : ByteFormat.gigabytes(total))
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(items.isEmpty ? "Belum ada yang dipilih" : "disk dibebaskan, paling banyak")
                .font(.system(size: 14)).foregroundStyle(Theme.dim)
        }
        ScrollView {
            if !items.isEmpty {
                VStack(spacing: 11) {
                    Rectangle().fill(Theme.line).frame(height: 1)
                    HStack(spacing: 8) {
                        Image(systemName: Section.clean.symbol).font(.system(size: 12))
                        Text(Section.clean.title)
                        Spacer()
                        Text(ByteFormat.gigabytes(total))
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
                    if !worktrees.isEmpty {
                        row("\(worktrees.count) pekerjaan selesai", worktrees.reduce(0) { $0 + $1.bytes })
                    }
                    ForEach(caches) { row($0.name, $0.bytes) }
                }
            }
        }
        .padding(.top, 20)
    }

    private func row(_ name: String, _ bytes: Int64) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.ink).lineLimit(1)
            Spacer()
            Text(ByteFormat.gigabytes(bytes)).foregroundStyle(Theme.dim)
        }
        .font(.system(size: 13.5))
    }

    private var button: some View {
        let done = state.planResults != nil
        let enabled = done || (!items.isEmpty && !state.isRunningPlan && !state.isScanningWork)
        return Button {
            if done { state.dismissResults() } else { isConfirming = true }
        } label: {
            HStack(spacing: 10) {
                if state.isRunningPlan { ProgressView().controlSize(.small) }
                Text(state.isRunningPlan ? "Membersihkan…" : done ? "Selesai" : "Jalankan rencana")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(enabled ? .white : Theme.dim)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(enabled ? Theme.brand : Theme.selected, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

private struct ResultList: View {
    let results: [PlanResult]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hasil").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(ByteFormat.gigabytes(results.reduce(0) { $0 + $1.freed }))
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text("dihapus").font(.system(size: 14)).foregroundStyle(Theme.dim)
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Rectangle().fill(Theme.line).frame(height: 1)
                ForEach(results) { result in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(result.item.name).foregroundStyle(Theme.ink).lineLimit(1)
                            Spacer()
                            if result.freed > 0 { Text(ByteFormat.gigabytes(result.freed)).foregroundStyle(Theme.dim) }
                        }
                        .font(.system(size: 13.5))
                        if let remark = result.remark {
                            Text(remark.prefix(1).uppercased() + remark.dropFirst())
                                .font(.system(size: 12.5)).foregroundStyle(Theme.amber)
                        }
                    }
                }
            }
        }
        .padding(.top, 20)
    }
}
