import PruneCore
import SwiftUI

struct PlanBar: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var isConfirming = false
    @State private var showsDetails = false
    @State private var autoOpened = false

    private var items: [PlanItem] { state.planItems }
    private var disk: [PlanItem] { items.filter { $0.isCleanup || $0.isOwnWork || $0.dockerThing != nil } }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var hasHomebrew: Bool { uninstalls.contains(where: \.isDeletedByHomebrew) }
    private var apps: [PlanItem] { items.filter(\.isApp) }
    private var hasResults: Bool { state.planResults != nil }

    /// Names what happens, because "run" alone could be read as a scan.
    private var actionLabel: String {
        switch (disk.isEmpty, apps.isEmpty, uninstalls.isEmpty) {
        case (true, true, true): tr("Nothing to run", "Belum ada yang dijalankan")
        case (false, true, true):
            (disk.allSatisfy(\.isCleanup) ? tr("Clean ", "Bersihkan ") : tr("Delete ", "Hapus ")) + ByteFormat.gigabytes(disk.total) + "…"
        case (true, false, true): tr("Quit ", "Tutup ") + counted(apps.count, "app", "app") + "…"
        case (true, true, false): "Uninstall " + counted(uninstalls.count, "app", "app") + "…"
        default: tr("Clean up now…", "Bersihkan sekarang…")
        }
    }

    private var caption: String {
        if items.isEmpty { return tr("Nothing selected yet", "Belum ada yang dipilih") }
        var extras: [String] = []
        if !apps.isEmpty, !disk.isEmpty || !uninstalls.isEmpty { extras.append("\(ByteFormat.appMemory(apps.total)) \(tr("of memory", "memori"))") }
        if !uninstalls.isEmpty, !disk.isEmpty { extras.append("\(ByteFormat.gigabytes(uninstalls.total)) \(hasHomebrew ? "uninstall" : tr("to the Trash", "ke Trash"))") }
        let main = !disk.isEmpty ? tr("of disk freed", "disk dibebaskan")
            : uninstalls.isEmpty ? tr("of memory freed", "memori dibebaskan") : hasHomebrew ? tr("of apps and their files", "app dan sisa filenya") : tr("moved to the Trash", "dipindah ke Trash")
        return main + (extras.isEmpty ? (uninstalls.isEmpty ? tr(", at most", ", paling banyak") : "") : ", plus " + extras.joined(separator: tr(" and ", " dan ")))
    }

    private var headline: String {
        if !disk.isEmpty { return ByteFormat.gigabytes(disk.total) }
        if !uninstalls.isEmpty { return ByteFormat.gigabytes(uninstalls.total) }
        return apps.isEmpty ? "0 GB" : ByteFormat.appMemory(apps.total)
    }

    private func freed(_ belongs: (PlanResult) -> Bool) -> Int64 {
        (state.planResults ?? []).filter(belongs).reduce(0) { $0 + $1.freed }
    }

    /// What happened, most important first. The first one is the big number.
    private var resultTotals: [(size: String, label: String)] {
        let disk = freed { !$0.isInTrash && !$0.item.isApp }
        let trash = freed(\.isInTrash)
        let memory = freed(\.item.isApp)
        var totals: [(size: String, label: String)] = []
        if disk > 0 { totals.append((size: ByteFormat.gigabytes(disk), label: tr("deleted", "dihapus"))) }
        if trash > 0 { totals.append((size: ByteFormat.gigabytes(trash), label: tr("to the Trash", "ke Trash"))) }
        if memory > 0 { totals.append((size: ByteFormat.appMemory(memory), label: tr("memory", "memori"))) }
        if totals.isEmpty { return [(size: "0 GB", label: tr("nothing changed", "tidak ada yang berubah"))] }
        return totals
    }

    private var resultCaption: String {
        let totals = resultTotals
        let extras = totals.dropFirst().map { "\($0.size) \($0.label)" }
        return totals[0].label + (extras.isEmpty ? "" : ", plus " + extras.joined(separator: tr(" and ", " dan ")))
    }

    private var title: String { hasResults ? tr("Result", "Hasil") : tr("Plan", "Rencana") }
    private var headlineText: String { hasResults ? resultTotals[0].size : headline }
    private var captionText: String { hasResults ? resultCaption : caption }

    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Text(headlineText)
                .font(.system(size: 36, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                HStack(spacing: 8) {
                    Text(captionText).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                    if let results = state.planResults {
                        let needsLook = results.filter { $0.remark != nil }.count
                        if needsLook > 0 {
                            Text(counted(needsLook, "item needs a look", "perlu dilihat"))
                                .font(.system(size: 13)).foregroundStyle(Theme.amber).lineLimit(1)
                        }
                    }
                }
            }
            detailsButton
            Spacer(minLength: 12)
            if !layout.isCompact { trailingNote }
            mainButton
        }
        .padding(.horizontal, layout.gutter)
        .frame(height: 92)
        .background(Theme.paper)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        .sheet(isPresented: $isConfirming) {
            PlanQuestion(items: items) { items, way in Task { await state.runPlan(items, way) } }
        }
        .onChange(of: hasResults) { _, hasResults in
            if hasResults {
                if !autoOpened { autoOpened = true; showsDetails = true }
            } else {
                autoOpened = false
                showsDetails = false
            }
        }
        .onAppear {
            if hasResults, !autoOpened { autoOpened = true; showsDetails = true }
        }
    }

    private var detailsButton: some View {
        Button(tr("Details", "Rincian")) { showsDetails = true }
            .buttonStyle(QuietButtonStyle())
            .disabled(!hasResults && items.isEmpty)
            .popover(isPresented: $showsDetails, arrowEdge: .top) {
                PlanDetails { showsDetails = false }
            }
    }

    @ViewBuilder private var trailingNote: some View {
        if hasResults {
            HStack(spacing: 5) {
                Text(tr("Something missing?", "Ada yang kurang?")).foregroundStyle(Theme.dim)
                Button(tr("Send feedback", "Kirim masukan")) { state.isGivingFeedback = true }
                    .buttonStyle(RowStyle()).fontWeight(.semibold).foregroundStyle(Theme.accent)
            }
            .font(.system(size: 13)).lineLimit(1)
        } else {
            Text(tr("Nothing changes until you confirm.", "Kamu konfirmasi dulu sebelum ada yang berubah."))
                .font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
        }
    }

    private var mainButton: some View {
        let done = hasResults
        // The sizes may still change, so nothing can be deleted until the scan is done.
        let isChecking = !done && !state.isRunningPlan && (state.isScanningWork || state.isLoadingPullRequests)
        let enabled = done || (!items.isEmpty && !state.isRunningPlan && !isChecking)
        return Button {
            if done {
                showsDetails = false
                state.dismissResults()
            } else {
                isConfirming = true
            }
        } label: {
            HStack(spacing: 10) {
                if state.isRunningPlan || isChecking { ProgressView().controlSize(.small) }
                Text(state.isRunningPlan ? tr("Running…", "Menjalankan…") : done ? tr("Close result", "Tutup hasil")
                    : isChecking ? tr("Checking your Mac…", "Memeriksa Mac kamu…") : actionLabel)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(enabled ? .white : Theme.dim)
            .padding(.horizontal, 26)
            .frame(height: 46)
            .background(enabled ? Theme.brand : Theme.selected, in: RoundedRectangle(cornerRadius: 11))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .disabled(!enabled)
    }
}
