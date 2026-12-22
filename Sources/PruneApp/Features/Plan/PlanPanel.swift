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
            Text("Kamu konfirmasi dulu sebelum ada yang berubah.")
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
        .alert(question, isPresented: $isConfirming) {
            Button(disk.isEmpty ? "Tutup app" : "Hapus sekarang", role: .destructive) { Task { await state.runPlan() } }
            Button("Batal", role: .cancel) {}
        } message: {
            Text(summary)
        }
    }

    private var items: [PlanItem] { state.planItems }
    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter(\.isCache) }
    private var disk: [PlanItem] { items.filter { !$0.isApp } }
    private var apps: [PlanItem] { items.filter(\.isApp) }

    private var question: String {
        if disk.isEmpty { return "Tutup \(apps.count) app?" }
        return "Hapus \(ByteFormat.gigabytes(disk.total))" + (apps.isEmpty ? "?" : " dan tutup \(apps.count) app?")
    }

    private var summary: String {
        var parts: [String] = []
        if !apps.isEmpty { parts.append("App yang ditutup: " + apps.map(\.name).joined(separator: ", ") + ".") }
        if !worktrees.isEmpty { parts.append("\(worktrees.count) pekerjaan selesai: " + worktrees.map(\.name).joined(separator: ", ") + ".") }
        if !caches.isEmpty { parts.append("File sementara: " + caches.map(\.name).joined(separator: ", ") + ".") }
        if !disk.isEmpty { parts.append("Yang dihapus tidak masuk ke Trash dan tidak bisa dikembalikan.") }
        return parts.joined(separator: "\n\n")
    }

    private var caption: String {
        if items.isEmpty { return "Belum ada yang dipilih" }
        if disk.isEmpty { return "memori dibebaskan, paling banyak" }
        return "disk dibebaskan" + (apps.isEmpty ? ", paling banyak" : ", plus \(ByteFormat.appMemory(apps.total)) memori")
    }

    @ViewBuilder private var planned: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rencana").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(items.isEmpty ? "0 GB" : disk.isEmpty ? ByteFormat.appMemory(apps.total) : ByteFormat.gigabytes(disk.total))
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.system(size: 14)).foregroundStyle(Theme.dim).lineLimit(1).minimumScaleFactor(0.85)
        }
        ScrollView {
            VStack(spacing: 22) {
                if !disk.isEmpty {
                    group(.clean, ByteFormat.gigabytes(disk.total)) {
                        if !worktrees.isEmpty { row("\(worktrees.count) pekerjaan selesai", ByteFormat.gigabytes(worktrees.total)) }
                        ForEach(caches) { row($0.name, $0.size) }
                    }
                }
                if !apps.isEmpty {
                    group(.optimize, ByteFormat.appMemory(apps.total)) {
                        ForEach(apps) { row("Tutup \($0.name)", $0.size) }
                    }
                }
            }
        }
        .padding(.top, 20)
    }

    private func group(_ section: Section, _ total: String, @ViewBuilder rows: () -> some View) -> some View {
        VStack(spacing: 11) {
            Rectangle().fill(Theme.line).frame(height: 1)
            HStack(spacing: 8) {
                Image(systemName: section.symbol).font(.system(size: 12)).frame(width: 14)
                Text(section.title)
                Spacer()
                Text(total)
            }
            .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
            rows()
        }
    }

    private func row(_ name: String, _ size: String) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.ink).lineLimit(1)
            Spacer()
            Text(size).foregroundStyle(Theme.dim)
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
                Text(state.isRunningPlan ? "Menjalankan…" : done ? "Selesai" : "Jalankan rencana")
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

    private var onlyApps: Bool { results.allSatisfy(\.item.isApp) }
    private var disk: Int64 { results.reduce(0) { $1.item.isApp ? $0 : $0 + $1.freed } }
    private var memory: Int64 { results.reduce(0) { $1.item.isApp ? $0 + $1.freed : $0 } }
    private var caption: String {
        if onlyApps { return "memori dari app yang ditutup" }
        return memory > 0 ? "dihapus, plus \(ByteFormat.appMemory(memory)) memori" : "dihapus"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Hasil").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(onlyApps ? ByteFormat.appMemory(memory) : ByteFormat.gigabytes(disk))
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.system(size: 14)).foregroundStyle(Theme.dim)
        }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Rectangle().fill(Theme.line).frame(height: 1)
                ForEach(results) { result in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Text(result.item.name).foregroundStyle(Theme.ink).lineLimit(1)
                            Spacer()
                            if result.freed > 0 { Text(result.freedSize).foregroundStyle(Theme.dim) }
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
