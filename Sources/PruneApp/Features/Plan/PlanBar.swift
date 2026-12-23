import PruneCore
import SwiftUI

struct PlanBar: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var isConfirming = false
    @State private var showsDetails = false
    @State private var autoOpened = false

    private var items: [PlanItem] { state.planItems }
    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter(\.isCache) }
    private var own: [PlanItem] { items.filter(\.isOwnWork) }
    private var disk: [PlanItem] { items.filter { $0.isCleanup || $0.isOwnWork } }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var apps: [PlanItem] { items.filter(\.isApp) }
    private var hasResults: Bool { state.planResults != nil }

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
            PlanQuestion(items: items) { way in Task { await state.runPlan(way) } }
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
                PlanPopover { detailsContent }
            }
    }

    @ViewBuilder private var trailingNote: some View {
        if hasResults {
            HStack(spacing: 5) {
                Text(tr("Something missing?", "Ada yang kurang?")).foregroundStyle(Theme.dim)
                Button(tr("Send feedback", "Kirim masukan")) { state.isGivingFeedback = true }
                    .buttonStyle(RowStyle()).fontWeight(.semibold).foregroundStyle(Theme.brand)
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
                Text(state.isRunningPlan ? tr("Running…", "Menjalankan…") : done ? tr("Done", "Selesai")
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

    @ViewBuilder private var detailsContent: some View {
        if let results = state.planResults {
            resultRows(results)
        } else {
            planned
        }
    }

    private var planned: some View {
        VStack(alignment: .leading, spacing: 22) {
            if !own.isEmpty {
                group(.work, ByteFormat.gigabytes(own.total)) {
                    ForEach(own) { row($0.name, $0.size) }
                    Text(tr("You choose next: the Trash, or delete for good.", "Nanti kamu pilih: ke Trash atau hapus permanen."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !worktrees.isEmpty || !caches.isEmpty {
                group(.clean, ByteFormat.gigabytes((worktrees + caches).total)) {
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
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private func resultRows(_ results: [PlanResult]) -> some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PlanPopover<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var contentHeight: CGFloat = 440

    var body: some View {
        ScrollView {
            content
                .padding(20)
                .frame(width: 380, alignment: .leading)
                .background(GeometryReader { box in
                    Color.clear.preference(key: PlanPopoverHeightKey.self, value: box.size.height)
                })
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 380)
        .frame(height: min(max(contentHeight, 1), 440))
        .background(.white)
        .onPreferenceChange(PlanPopoverHeightKey.self) { contentHeight = $0 }
    }
}

private struct PlanPopoverHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
