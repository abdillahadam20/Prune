import PruneCore
import SwiftUI

/// What the plan holds, or what happened after it ran. Opens above the plan bar.
struct PlanDetails: View {
    @Environment(AppState.self) private var state
    let close: () -> Void
    private let tallest: CGFloat = 400

    private var items: [PlanItem] { state.planItems }
    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter { $0.isCache || $0.isDocker || $0.dockerThing != nil } }
    private var own: [PlanItem] { items.filter(\.isOwnWork) }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var apps: [PlanItem] { items.filter(\.isApp) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            // A scroll view has no height of its own, so a hidden copy of the rows gives it one.
            // Measuring it with a preference came back as 0 and left an empty strip.
            padded.hidden()
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxHeight: tallest, alignment: .top)
                .fixedSize(horizontal: false, vertical: true)
                .overlay { ScrollView { padded }.scrollBounceBehavior(.basedOnSize) }
        }
        .frame(width: 380)
        .background(Theme.solid)
    }

    private var header: some View {
        HStack {
            Text(state.planResults == nil ? tr("In the plan", "Isi rencana") : tr("Result", "Hasil"))
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
            Spacer()
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
                    .frame(width: 28, height: 28).background(Theme.selected, in: Circle()).contentShape(Circle())
            }
            .buttonStyle(RowStyle())
            .keyboardShortcut(.cancelAction)
            .help(tr("Close", "Tutup"))
            .accessibilityLabel(tr("Close", "Tutup"))
        }
        .padding(.leading, 20).padding(.trailing, 14).padding(.top, 14).padding(.bottom, 12)
    }

    private var padded: some View {
        rows.padding(.horizontal, 20).padding(.bottom, 20).frame(width: 380, alignment: .leading)
    }

    @ViewBuilder private var rows: some View {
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
                    ForEach(own) { link($0) }
                    Text(tr("You choose next: the Trash, or delete for good.", "Nanti kamu pilih: ke Trash atau hapus permanen."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !worktrees.isEmpty || !caches.isEmpty {
                group(.clean, ByteFormat.gigabytes((worktrees + caches).total)) {
                    if !worktrees.isEmpty { row(counted(worktrees.count, "finished task", "pekerjaan selesai"), ByteFormat.gigabytes(worktrees.total)) { state.openFinishedTasks() } }
                    ForEach(caches) { link($0) }
                }
            }
            if !apps.isEmpty {
                group(.optimize, ByteFormat.appMemory(apps.total)) {
                    ForEach(apps) { link($0, tr("Quit \($0.name)", "Tutup \($0.name)")) }
                }
            }
            if !uninstalls.isEmpty {
                group(.uninstall, ByteFormat.gigabytes(uninstalls.total)) {
                    ForEach(uninstalls) { link($0) }
                    if uninstalls.contains(where: { !$0.isDeletedByHomebrew }) { Text(tr("The disk space comes back once you empty the Trash.", "Ruang disk baru kembali setelah Trash dikosongkan."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        .frame(maxWidth: .infinity, alignment: .leading) }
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

    private func link(_ item: PlanItem, _ name: String? = nil) -> some View {
        row(name ?? item.name, item.size) { state.open(item) }
    }

    /// Goes to where it lives, so nobody has to look for it.
    private func row(_ name: String, _ size: String, open: @escaping () -> Void) -> some View {
        Button {
            close()
            open()
        } label: {
            HStack(spacing: 8) {
                Text(name).foregroundStyle(Theme.ink).lineLimit(1)
                Spacer()
                Text(size).foregroundStyle(Theme.dim)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint)
            }
            .font(.system(size: 13.5)).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(tr("Show where it is", "Tampilkan tempatnya"))
    }

    /// What macOS says before and after, next to what the rows above add up to.
    private func measured(_ change: UsageChange, freed: Int64) -> some View {
        func line(_ name: String, _ before: String, _ after: String) -> some View {
            HStack(spacing: 6) {
                Text(name).foregroundStyle(Theme.ink)
                Spacer()
                Text(before).foregroundStyle(Theme.dim)
                Image(systemName: "arrow.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint)
                    .accessibilityLabel(tr("to", "menjadi"))
                Text(after).fontWeight(.medium).foregroundStyle(Theme.ink)
            }
            .font(.system(size: 13.5)).monospacedDigit().lineLimit(1)
        }
        let (before, after) = (change.before, change.after)
        return VStack(alignment: .leading, spacing: 9) {
            Rectangle().fill(Theme.line).frame(height: 1)
            Text(tr("Before and after", "Sebelum dan sesudah")).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
            line(tr("Memory used", "Memori terpakai"), ByteFormat.memory(before.memoryUsed, unit: false), ByteFormat.memory(after.memoryUsed))
            line("Swap", ByteFormat.memory(before.swapUsed, unit: false), ByteFormat.memory(after.swapUsed))
            line(tr("Free disk space", "Disk kosong"), ByteFormat.gigabytes(before.diskFree), ByteFormat.gigabytes(after.diskFree))
            if change.fellShort(of: freed) {
                Text(tr("Memory did not drop as much as the apps used. Other apps took it, or macOS used it for what was in swap.",
                        "Memori tidak turun sebanyak yang tadi dipakai app-nya. Dipakai app lain, atau dipakai macOS untuk isi swap."))
                    .font(.system(size: 12.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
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
            if let change = state.planChange { measured(change, freed: results.filter(\.item.isApp).reduce(0) { $0 + $1.freed }) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
