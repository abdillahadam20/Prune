import PruneCore
import SwiftUI

struct OverviewView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    if state.isScanningSystem {
                        ScanSection().transition(.opacity)
                    } else if let usage = state.usage {
                        ScoreRow(score: HealthScore(usage), usage: usage)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .snows(state.season == .christmas).transition(.opacity)
                    } else {
                        ScanStatus()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
                VStack(spacing: 14) {
                    GeometryReader { box in
                        let room = max(box.size.width - 14, 0)
                        HStack(spacing: 14) {
                            CleanHomeCard().frame(width: room * 7 / 12, height: box.size.height).tourStop(.clean)
                            DiskHomeCard().frame(width: room * 5 / 12, height: box.size.height)
                        }
                    }
                    .frame(height: 280)
                    HStack(spacing: 14) {
                        OptimizeHomeCard().frame(maxWidth: .infinity, maxHeight: .infinity)
                        UninstallHomeCard().frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .frame(height: 214)
                    HStack(spacing: 14) {
                        WorkHomeCard().frame(maxWidth: .infinity, maxHeight: .infinity)
                        if !state.gitRepos.isEmpty {
                            GitHomeCard().frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }
                    .frame(height: 232)
                    DeviceCard()
                }
                .padding(.top, 20)
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 26)
            .padding(.bottom, 32)
            .animation(.easeInOut(duration: 0.35), value: state.isScanningSystem)
        }
    }
}

/// Scans everything again. Scanning only reads; deleting happens in the plan.
private struct ScanStatus: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 14) {
            if let step = state.scanStep {
                ProgressView().controlSize(.small)
                Text(step.title)
            } else {
                Button { Task { await state.scanSystem() } } label: {
                    Label(tr("Scan system", "Pindai sistem"), systemImage: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 20).frame(height: 42)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 11))
                        .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .fixedSize()
                .tourStop(.scan)
                .help(tr("Looks at everything again. Nothing is deleted.", "Memeriksa semuanya lagi. Tidak ada yang dihapus."))
                .disabled(state.isRunningPlan)
                if let date = state.scannedAt {
                    Text(Date().timeIntervalSince(date) < 60 ? tr("Scanned just now", "Baru saja dipindai") : tr("Scanned ", "Dipindai ") + ago(date))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .font(.system(size: 14)).foregroundStyle(Theme.dim).lineLimit(2)
        .frame(minHeight: 42)
    }
}

// MARK: - Score

private struct ScoreRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let score: HealthScore
    let usage: SystemUsage

    var body: some View {
        Group {
            if layout.isCompact {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(alignment: .center, spacing: 24) {
                        number
                        summary
                    }
                    meters
                }
            } else {
                HStack(alignment: .center, spacing: 44) {
                    number
                    summary
                    Spacer(minLength: 0)
                    meters
                }
            }
        }
    }

    private var number: some View {
        let size: CGFloat = layout.isCompact ? 84 : 104, scale = size / 104
        return Text("\(score.value)")
            .font(.system(size: size, weight: .bold)).monospacedDigit()
            .kerning(-4).foregroundStyle(Theme.ink).fixedSize()
            .staysDry()
            .overlay(alignment: .bottom) {
                if state.season == .christmas { SnowDrift().frame(height: 18 * scale).padding(.horizontal, -10).offset(x: -2, y: -15 * scale) }
            }
            .overlay(alignment: .topLeading) {
                if let season = state.season {
                    ScoreHat(season: season).frame(width: 76 * scale, height: 64 * scale).offset(x: -13 * scale, y: -23 * scale)
                }
            }
            .accessibilityLabel(tr("Score \(score.value) out of 100", "Skor \(score.value) dari 100"))
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(headline).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Text(explanation).font(.system(size: 15)).lineSpacing(4).foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
            // Right under what it found, where the eye already is.
            ScanStatus().padding(.top, 6)
        }
        .staysDry()
        .frame(maxWidth: 480, alignment: .leading)
    }

    private var meters: some View {
        HStack(alignment: .top, spacing: 18) {
            MiniGraph(label: "CPU", value: state.cpuHistory.last.map { "\(Int(($0.load * 100).rounded()))%" } ?? "…",
                      points: state.cpuHistory.map { (date: $0.date, share: $0.load) }, tint: Theme.blue)
            MiniGraph(label: tr("Memory", "Memori"), value: memoryValue,
                      points: state.memoryHistory.map { (date: $0.date, share: share($0.used, usage.memoryTotal)) }, tint: Theme.green)
            Meter(label: "Swap", value: swapValue,
                  share: share(usage.swapUsed, usage.swapTotal))
            Meter(label: "Disk",
                  value: ByteFormat.gigabytes(usage.diskFree) + " " + tr("free", "kosong"),
                  share: share(usage.diskTotal - usage.diskFree, usage.diskTotal))
        }
        .staysDry()
    }

    private var memoryValue: String {
        ByteFormat.memory(usage.memoryUsed, unit: false) + " " + tr("of", "dari") + " "
            + ByteFormat.memory(usage.memoryTotal, digits: 0)
    }

    private var swapValue: String {
        guard usage.swapUsed > 0 else { return tr("Not used", "Tidak dipakai") }
        return ByteFormat.memory(usage.swapUsed, unit: false) + " " + tr("of", "dari") + " "
            + ByteFormat.memory(usage.swapTotal)
    }

    private func share(_ part: Int64, _ total: Int64) -> Double {
        guard total > 0 else { return 0 }
        return min(max(Double(part) / Double(total), 0), 1)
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

/// The last five minutes in a small line. The right edge is now.
private struct MiniGraph: View {
    let label: String
    let value: String
    let points: [(date: Date, share: Double)]
    let tint: Color

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(label).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
                Spacer(minLength: 0)
                Text(value).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            GeometryReader { box in
                let line = line(in: box.size)
                if let first = line.first, let last = line.last {
                    Path { path in
                        path.addLines(line)
                        path.addLine(to: CGPoint(x: last.x, y: box.size.height))
                        path.addLine(to: CGPoint(x: first.x, y: box.size.height))
                    }
                    .fill(tint.opacity(0.18))
                    Path { $0.addLines(line) }.stroke(tint, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
                }
            }
            .frame(height: 40)
            .background(Theme.rail)
            .clipShape(RoundedRectangle(cornerRadius: 7))
        }
        .frame(width: 160)
        .help(tr("The last 5 minutes", "5 menit terakhir"))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(value)")
    }

    private func line(in size: CGSize) -> [CGPoint] {
        guard let now = points.last?.date else { return [] }
        return points.map { point in
            let x = 1 - now.timeIntervalSince(point.date) / MemoryChart.window
            return CGPoint(x: size.width * max(x, 0), y: 2 + (size.height - 3) * (1 - min(max(point.share, 0), 1)))
        }
    }
}

private struct Meter: View {
    let label: String
    let value: String
    let share: Double

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(label).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
                Spacer(minLength: 0)
                Text(value).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(share > 0.85 ? Theme.red : Theme.ink)
                        .frame(width: box.size.width * share)
                }
            }
            .frame(height: 4)
        }
        .frame(width: 160)
        .accessibilityElement(children: .combine)
    }
}
