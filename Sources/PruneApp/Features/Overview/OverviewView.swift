import PruneCore
import SwiftUI

struct OverviewView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 14) {
                    Text(Date().formatted(.dateTime.weekday(.wide).day().month(.wide).locale(Language.current.locale)))
                    Spacer(minLength: 0)
                    ScanStatus()
                }
                .font(.system(size: 14)).foregroundStyle(Theme.dim).lineLimit(1)
                .frame(height: 32)
                if state.isScanningSystem {
                    ScanSection().padding(.top, 8).transition(.opacity)
                } else if let usage = state.usage {
                    ScoreSection(score: HealthScore(usage), usage: usage).transition(.opacity)
                }
                FindingsSection().padding(.top, 36)
                if let usage = state.usage {
                    DiskSection(usage: usage, storage: state.storage).padding(.top, 36)
                }
                ActiveWorkSection().padding(.top, 28)
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 60)
            .padding(.bottom, 40)
            .animation(.easeInOut(duration: 0.35), value: state.isScanningSystem)
        }
    }
}

/// Scans everything again. Scanning only reads; deleting happens in the plan.
private struct ScanStatus: View {
    @Environment(AppState.self) private var state

    var body: some View {
        if state.isScanningSystem {
            EmptyView()
        } else if let step = state.scanStep {
            ProgressView().controlSize(.small)
            Text(step.title)
        } else {
            if let date = state.scannedAt {
                Text(Date().timeIntervalSince(date) < 60 ? tr("Scanned just now", "Baru saja dipindai") : tr("Scanned ", "Dipindai ") + ago(date))
            }
            Button { Task { await state.scanSystem() } } label: {
                Label(tr("Scan system", "Pindai sistem"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(QuietButtonStyle(isTinted: true))
            .fixedSize()
            .help(tr("Looks at everything again. Nothing is deleted.", "Memeriksa semuanya lagi. Tidak ada yang dihapus."))
            .disabled(state.isRunningPlan)
        }
    }
}

// MARK: - Score

private struct ScoreSection: View {
    @Environment(\.layout) private var layout
    let score: HealthScore
    let usage: SystemUsage

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            HStack(alignment: .center, spacing: layout.isCompact ? 24 : 44) {
                Text("\(score.value)")
                    .font(.system(size: layout.isCompact ? 96 : 136, weight: .bold)).monospacedDigit()
                    .kerning(-4).foregroundStyle(Theme.ink).fixedSize()
                    .accessibilityLabel(tr("Score \(score.value) out of 100", "Skor \(score.value) dari 100"))
                VStack(alignment: .leading, spacing: 10) {
                    Text(headline).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(explanation).font(.system(size: 15)).lineSpacing(4).foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            ScoreScale(score: score)
        }
    }

    private var headline: String {
        switch score.level {
        case .healthy: tr("Your Mac is healthy", "Mac kamu sehat")
        case .untidy: tr("Your Mac needs tidying", "Mac kamu perlu dirapikan")
        case .troubled: tr("Your Mac is running out of room", "Mac kamu kehabisan ruang")
        }
    }

    private var explanation: String {
        let reasons = score.problems.map { problem in
            switch problem {
            case .disk: tr("only \(ByteFormat.gigabytes(usage.diskFree)) of disk is left", "disk tinggal \(ByteFormat.gigabytes(usage.diskFree))")
            case .swap: tr("memory is spilling to disk", "memori sudah meluber ke disk")
            case .memory: tr("memory is almost full", "memori hampir penuh")
            }
        }
        guard !reasons.isEmpty else { return tr("There is plenty of disk space and memory.", "Ruang disk dan memori masih lega.") }
        let text = reasons.count == 1 ? reasons[0] : reasons.dropLast().joined(separator: ", ") + tr(" and ", " dan ") + reasons.last!
        if score.level == .healthy { return tr("Still fine, but \(text).", "Masih aman, tapi \(text).") }
        return text.prefix(1).uppercased() + text.dropFirst() + "."
    }
}

private struct ScoreScale: View {
    let score: HealthScore

    var body: some View {
        GeometryReader { box in
            let width = box.size.width
            ZStack(alignment: .topLeading) {
                band(tr("In trouble", "Bermasalah"), from: 0, to: HealthScore.untidyFrom, level: .troubled, tint: Theme.red, width: width)
                band(tr("Needs tidying", "Perlu dirapikan"), from: HealthScore.untidyFrom, to: HealthScore.healthyFrom, level: .untidy, tint: Theme.amber, width: width)
                band(tr("Healthy", "Sehat"), from: HealthScore.healthyFrom, to: 100, level: .healthy, tint: Theme.green, width: width)
                Circle().fill(Theme.ink).overlay(Circle().stroke(.white, lineWidth: 3))
                    .frame(width: 18, height: 18)
                    .offset(x: min(max(width * CGFloat(score.value) / 100 - 9, 0), width - 18), y: -6)
            }
        }
        .frame(height: 32)
        .accessibilityHidden(true)
    }

    private func band(_ name: String, from: Int, to: Int, level: HealthScore.Level, tint: Color, width: CGFloat) -> some View {
        let current = score.level == level
        return VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(current ? tint : Theme.selected.opacity(0.6)).frame(height: 6)
            Text(name).font(.system(size: 12.5, weight: current ? .semibold : .regular))
                .foregroundStyle(current ? Theme.ink : Theme.dim)
        }
        .frame(width: width * CGFloat(to - from) / 100 - 3)
        .offset(x: width * CGFloat(from) / 100)
    }
}

// MARK: - Findings

private struct FindingsSection: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(Theme.line).frame(height: 1)
            FindingRow(section: .clean, tint: Theme.green, detail: cleanDetail,
                       value: state.cleanable.map(ByteFormat.gigabytes), shares: cleanShares)
            FindingRow(section: .optimize, tint: Theme.amber, detail: memoryDetail)
            FindingRow(section: .uninstall, tint: Theme.violet, detail: uninstallDetail,
                       value: state.rareApps.isEmpty ? nil : ByteFormat.gigabytes(state.rareApps.reduce(0) { $0 + $1.bytes }))
        }
    }

    private var cleanDetail: String {
        guard let storage = state.storage else { return tr("Measuring sizes…", "Menghitung ukuran…") }
        if state.cleanItems.isEmpty { return tr("Nothing to clean", "Tidak ada yang perlu dibersihkan") }
        let done = state.doneWork.count
        let caches = counted(storage.caches.count, "kind", "jenis") + tr(" of temporary files", " file sementara")
        return done == 0 ? caches : counted(done, "finished task", "pekerjaan selesai") + tr(" and ", " dan ") + caches
    }

    private var cleanShares: [Int64] {
        guard let storage = state.storage else { return [] }
        return ([state.doneWorkSize] + storage.caches.map(\.bytes)).filter { $0 > 0 }.sorted(by: >)
    }

    private var uninstallDetail: String {
        guard let installed = state.installed else { return tr("Checking apps…", "Memeriksa app…") }
        let rare = state.rareApps.count
        return rare == 0 ? counted(installed.count, "app", "app") + tr(" installed, none rarely used", " terpasang, tidak ada yang jarang dipakai") : counted(rare, "rarely used app", "app jarang dipakai")
    }

    private var memoryDetail: String {
        guard let usage = state.usage else { return tr("Reading memory…", "Membaca memori…") }
        let percent = Int((Double(usage.memoryUsed) / Double(usage.memoryTotal) * 100).rounded())
        return tr("Memory \(percent)% used, ", "Memori terpakai \(percent)%, ") + (usage.swapUsed == 0 ? tr("no swap", "swap tidak dipakai") : "swap \(ByteFormat.memory(usage.swapUsed))")
    }
}

private struct FindingRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let section: Section
    let tint: Color
    let detail: String
    var value: String?
    var shares: [Int64] = []

    var body: some View {
        Button { state.section = section } label: {
            VStack(spacing: 0) {
                HStack(spacing: 18) {
                    Image(systemName: section.symbol)
                        .font(.system(size: 16, weight: .medium)).foregroundStyle(tint)
                        .frame(width: 40, height: 40)
                        .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(section.title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(detail).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if !layout.isCompact, !shares.isEmpty { ShareBar(shares: shares, tint: tint).frame(width: 168, height: 10) }
                    if let value {
                        Text(value).font(.system(size: 22, weight: .medium)).foregroundStyle(Theme.ink).fixedSize()
                    }
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.faint)
                }
                .frame(height: 79)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}

/// What a total is made of: biggest first, fading out.
private struct ShareBar: View {
    let shares: [Int64]
    let tint: Color

    var body: some View {
        GeometryReader { box in
            let total = Double(max(shares.reduce(0, +), 1))
            let room = box.size.width - CGFloat(shares.count - 1) * 2
            HStack(spacing: 2) {
                ForEach(Array(shares.enumerated()), id: \.offset) { index, share in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(tint.opacity(max(1 - Double(index) * 0.22, 0.25)))
                        .frame(width: max(room * Double(share) / total, 0))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Disk

private struct DiskSection: View {
    @Environment(AppState.self) private var state
    let usage: SystemUsage
    let storage: StorageScan?

    private struct Part: Identifiable {
        let name: String
        let bytes: Int64
        let color: Color
        var id: String { name }
    }

    private var parts: [Part] {
        let used = usage.diskTotal - usage.diskFree
        let free = Part(name: tr("Free", "Kosong"), bytes: usage.diskFree, color: Theme.track)
        guard let storage else { return [Part(name: tr("Used", "Terpakai"), bytes: used, color: Theme.faint), free] }
        let rest = max(used - storage.projects - storage.applications - storage.cacheTotal, 0)
        return [
            Part(name: tr("Projects", "Proyek"), bytes: storage.projects, color: Theme.blue),
            Part(name: tr("Apps", "Aplikasi"), bytes: storage.applications, color: Theme.violet),
            Part(name: tr("Temporary files", "File sementara"), bytes: storage.cacheTotal, color: Theme.amber),
            Part(name: tr("System and other", "Sistem dan lainnya"), bytes: rest, color: Theme.faint),
            free,
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline, spacing: 20) {
                Text(tr("On your disk", "Isi disk")).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                Text("\(ByteFormat.gigabytes(usage.diskFree)) \(tr("free of", "kosong dari")) \(ByteFormat.gigabytes(usage.diskTotal))")
                    .font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                Spacer(minLength: 0)
                Button { state.section = .diskMap } label: {
                    HStack(spacing: 6) {
                        Text(tr("See what is on it", "Lihat isinya"))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brand)
                }
                .buttonStyle(RowStyle())
            }
            GeometryReader { box in
                let total = Double(max(parts.reduce(0) { $0 + $1.bytes }, 1))
                let room = box.size.width - CGFloat(parts.count - 1) * 3
                HStack(spacing: 3) {
                    ForEach(parts) { part in
                        RoundedRectangle(cornerRadius: 4).fill(part.color)
                            .frame(width: max(room * Double(part.bytes) / total, 0))
                    }
                }
            }
            .frame(height: 30)
            .accessibilityHidden(true)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 8, alignment: .topLeading)], alignment: .leading, spacing: 14) {
                ForEach(parts) { part in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2).fill(part.color).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(part.name).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
                            Text(ByteFormat.gigabytes(part.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

// MARK: - Active work

private struct ActiveWorkSection: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let active = state.openWork.filter { $0.category() == .active }
            .sorted { ($0.lastCommit ?? .distantPast) > ($1.lastCommit ?? .distantPast) }
        let cards = active.isEmpty
            ? state.activeFolders.map { folder in
                Card(id: folder.url.path, symbol: folder.symbol, title: folder.name, detail: folder.changed) { state.open(folder) }
            }
            : active.map { item in
                Card(id: item.worktree.path, symbol: WorkCategory.active.symbol, title: item.displayName, detail: item.repo.lastPathComponent) { state.open(item) }
            }
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                Rectangle().fill(Theme.line).frame(height: 1)
                HStack {
                    Text(tr("In progress", "Sedang dikerjakan")).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(active.isEmpty ? counted(cards.count, "folder", "folder") : counted(cards.count, "task", "pekerjaan"))
                        .font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                HStack(alignment: .top, spacing: 16) {
                    ForEach(cards.prefix(3)) { card in
                        Button(action: card.open) {
                            HStack(spacing: 12) {
                                Image(systemName: card.symbol)
                                    .font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.blue)
                                    .frame(width: 36, height: 36)
                                    .background(Theme.blue.opacity(0.15), in: RoundedRectangle(cornerRadius: 9))
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(card.title).font(.system(size: 14, weight: .medium)).foregroundStyle(Theme.ink)
                                    Text(card.detail).font(.system(size: 12)).foregroundStyle(Theme.dim)
                                }
                                .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(RowStyle())
                        .help(card.title)
                    }
                }
            }
        }
    }

    private struct Card: Identifiable {
        let id: String
        let symbol: String
        let title: String
        let detail: String
        let open: () -> Void
    }
}
