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
            Text(tr("Nothing changes until you confirm.", "Kamu konfirmasi dulu sebelum ada yang berubah."))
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
            Button(confirmLabel, role: .destructive) { Task { await state.runPlan() } }
            Button(tr("Cancel", "Batal"), role: .cancel) {}
        } message: {
            Text(summary)
        }
    }

    private var items: [PlanItem] { state.planItems }
    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter(\.isCache) }
    private var disk: [PlanItem] { items.filter(\.startsTicked) }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var apps: [PlanItem] { items.filter(\.isApp) }

    private var question: String {
        var steps: [String] = []
        if !disk.isEmpty { steps.append(tr("delete ", "hapus ") + ByteFormat.gigabytes(disk.total)) }
        if !apps.isEmpty { steps.append(tr("quit ", "tutup ") + counted(apps.count, "app", "app")) }
        if !uninstalls.isEmpty { steps.append("uninstall " + counted(uninstalls.count, "app", "app")) }
        let text = steps.count > 1 ? steps.dropLast().joined(separator: ", ") + tr(" and ", " dan ") + steps.last! : steps.first ?? ""
        return text.prefix(1).uppercased() + text.dropFirst() + "?"
    }

    /// Names what happens, because "run" alone could be read as a scan.
    private var actionLabel: String {
        switch (disk.isEmpty, apps.isEmpty, uninstalls.isEmpty) {
        case (true, true, true): tr("Nothing to run", "Belum ada yang dijalankan")
        case (false, true, true): tr("Delete ", "Hapus ") + ByteFormat.gigabytes(disk.total) + "…"
        case (true, false, true): tr("Quit ", "Tutup ") + counted(apps.count, "app", "app") + "…"
        case (true, true, false): "Uninstall " + counted(uninstalls.count, "app", "app") + "…"
        default: tr("Clean up now…", "Bersihkan sekarang…")
        }
    }

    private var confirmLabel: String {
        if !disk.isEmpty { return tr("Delete now", "Hapus sekarang") }
        return uninstalls.isEmpty ? tr("Quit apps", "Tutup app") : tr("Uninstall now", "Uninstall sekarang")
    }

    private var summary: String {
        var parts: [String] = []
        if !apps.isEmpty { parts.append(tr("Apps to quit: ", "App yang ditutup: ") + apps.map(\.name).joined(separator: ", ") + ".") }
        if !worktrees.isEmpty { parts.append(counted(worktrees.count, "finished task", "pekerjaan selesai") + ": " + worktrees.map(\.name).joined(separator: ", ") + ".") }
        if !caches.isEmpty { parts.append(tr("Temporary files: ", "File sementara: ") + caches.map(\.name).joined(separator: ", ") + ".") }
        if !disk.isEmpty { parts.append(tr("Tasks and temporary files do not go to the Trash and cannot be brought back.", "Pekerjaan dan file sementara tidak masuk ke Trash dan tidak bisa dikembalikan.")) }
        if !uninstalls.isEmpty {
            parts.append("Uninstall: " + uninstalls.map(\.name).joined(separator: ", ")
                + tr(". The apps, their settings and saved data move to the Trash, so you can still put them back.",
                     ". App, pengaturan, dan data tersimpannya dipindah ke Trash, jadi masih bisa dikembalikan."))
        }
        return parts.joined(separator: "\n\n")
    }

    private var caption: String {
        if items.isEmpty { return tr("Nothing selected yet", "Belum ada yang dipilih") }
        var extras: [String] = []
        if !apps.isEmpty, !disk.isEmpty || !uninstalls.isEmpty { extras.append("\(ByteFormat.appMemory(apps.total)) \(tr("of memory", "memori"))") }
        if !uninstalls.isEmpty, !disk.isEmpty { extras.append("\(ByteFormat.gigabytes(uninstalls.total)) \(tr("to the Trash", "ke Trash"))") }
        let main = !disk.isEmpty ? tr("of disk freed", "disk dibebaskan")
            : uninstalls.isEmpty ? tr("of memory freed", "memori dibebaskan") : tr("moved to the Trash", "dipindah ke Trash")
        return main + (extras.isEmpty ? (uninstalls.isEmpty ? tr(", at most", ", paling banyak") : "") : ", plus " + extras.joined(separator: tr(" and ", " dan ")))
    }

    private var headline: String {
        if !disk.isEmpty { return ByteFormat.gigabytes(disk.total) }
        if !uninstalls.isEmpty { return ByteFormat.gigabytes(uninstalls.total) }
        return apps.isEmpty ? "0 GB" : ByteFormat.appMemory(apps.total)
    }

    @ViewBuilder private var planned: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("Plan", "Rencana")).font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(headline)
                .font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(caption).font(.system(size: 14)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
        }
        ScrollView {
            VStack(spacing: 22) {
                if !disk.isEmpty {
                    group(.clean, ByteFormat.gigabytes(disk.total)) {
                        if !worktrees.isEmpty { row(counted(worktrees.count, "finished task", "pekerjaan selesai"), ByteFormat.gigabytes(worktrees.total)) }
                        ForEach(caches) { row($0.name, $0.size) }
                    }
                }
                if !apps.isEmpty {
                    group(.optimize, ByteFormat.appMemory(apps.total)) {
                        ForEach(apps) { row(tr("Quit \($0.name)", "Tutup \($0.name)"), $0.size) }
                    }
                }
                if !uninstalls.isEmpty {
                    group(.uninstall, ByteFormat.gigabytes(uninstalls.total)) {
                        ForEach(uninstalls) { row($0.name, $0.size) }
                        Text(tr("The disk space comes back once you empty the Trash.", "Ruang disk baru kembali setelah Trash dikosongkan."))
                            .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
        let enabled = done || (!items.isEmpty && !state.isRunningPlan && !state.isScanningWork && !state.isLoadingPullRequests)
        return Button {
            if done { state.dismissResults() } else { isConfirming = true }
        } label: {
            HStack(spacing: 10) {
                if state.isRunningPlan { ProgressView().controlSize(.small) }
                Text(state.isRunningPlan ? tr("Running…", "Menjalankan…") : done ? tr("Done", "Selesai") : actionLabel)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(enabled ? .white : Theme.dim)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(enabled ? Theme.brand : Theme.selected, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .disabled(!enabled)
    }
}

private struct ResultList: View {
    let results: [PlanResult]

    private func freed(_ belongs: (PlanItem) -> Bool) -> Int64 {
        results.filter { belongs($0.item) }.reduce(0) { $0 + $1.freed }
    }

    /// What happened, most important first. The first one is the big number.
    private var totals: [(size: String, label: String)] {
        let disk = freed(\.startsTicked), trash = freed(\.isUninstall), memory = freed(\.isApp)
        var totals: [(String, String)] = []
        if disk > 0 { totals.append((ByteFormat.gigabytes(disk), tr("deleted", "dihapus"))) }
        if trash > 0 { totals.append((ByteFormat.gigabytes(trash), tr("to the Trash", "ke Trash"))) }
        if memory > 0 { totals.append((ByteFormat.appMemory(memory), tr("memory", "memori"))) }
        return totals.isEmpty ? [("0 GB", tr("nothing changed", "tidak ada yang berubah"))] : totals
    }

    private var caption: String {
        let extras = totals.dropFirst().map { "\($0.size) \($0.label)" }
        return totals[0].label + (extras.isEmpty ? "" : ", plus " + extras.joined(separator: tr(" and ", " dan ")))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(tr("Result", "Hasil")).font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(totals[0].size)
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
