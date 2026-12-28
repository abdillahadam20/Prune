import PruneCore
import SwiftUI

/// Takes the place of the score while the whole system is scanned.
struct ScanSection: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = Date()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: state.scanStep == nil)) { timeline in
            content(now: timeline.date)
        }
        .accessibilityElement(children: .combine)
        .onChange(of: state.scanStep) { old, _ in
            if let old { ScanPace.remember(Date().timeIntervalSince(started), for: old) }
            started = Date()
        }
    }

    private func content(now: Date) -> some View {
        let done = state.scanStep?.rawValue ?? ScanStep.allCases.count
        let share = state.scanStep.map { ScanPace.share(after: now.timeIntervalSince(started), of: $0) } ?? 0
        return VStack(alignment: .leading, spacing: 26) {
            HStack(spacing: layout.isCompact ? 24 : 44) {
                GrowingTree(grown: done).frame(height: layout.isCompact ? 92 : 137)
                VStack(alignment: .leading, spacing: 10) {
                    Text(state.scanStep == nil ? tr("Your Mac is checked", "Mac kamu sudah diperiksa") : tr("Checking your Mac", "Memeriksa Mac kamu"))
                        .font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Text(state.scanStep?.title ?? tr("Everything below is up to date.", "Semua angka di bawah sudah yang terbaru."))
                        .font(.system(size: 15)).foregroundStyle(Theme.dim)
                    Text(tr("Scanning only looks. Nothing is deleted.", "Pindai hanya melihat. Tidak ada yang dihapus."))
                        .font(.system(size: 13)).foregroundStyle(Theme.faint)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .trailing) {
                if state.season == .newYear {
                    // The room the words never reach, and a little of the empty edge above.
                    GeometryReader { box in
                        let room = max(box.size.width - (layout.isCompact ? 480 : 600), 0)
                        ScanFireworks(isDone: state.scanStep == nil).frame(width: room, height: box.size.height + 20)
                            .offset(x: box.size.width - room, y: -20)
                    }
                }
            }
            HStack(alignment: .top, spacing: 3) {
                ForEach(ScanStep.allCases, id: \.self) { step in
                    part(step, isDone: step.rawValue < done, isActive: step == state.scanStep, share: share, now: now)
                }
            }
        }
    }

    private func part(_ step: ScanStep, isDone: Bool, isActive: Bool, share: Double, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            GeometryReader { box in
                let width = isDone ? box.size.width : isActive ? max(box.size.width * share, 6) : 0
                ZStack(alignment: .leading) {
                    Capsule().fill(isActive ? Theme.green.opacity(0.3) : Theme.selected.opacity(0.6))
                    Capsule().fill(Theme.green)
                        .overlay(alignment: .leading) { if isActive, !reduceMotion { shine(over: width, now: now) } }
                        .clipShape(Capsule())
                        .frame(width: width)
                        // Runs to the end once the step is really done.
                        .animation(.easeOut(duration: 0.45), value: isDone)
                }
            }
            .frame(height: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(step.name).font(.system(size: 12.5, weight: isActive ? .semibold : .regular))
                    .foregroundStyle(isDone || isActive ? Theme.ink : Theme.dim)
                // Old numbers would mislead, so a result shows only after its step.
                Text(isDone ? result(of: step) : " ").font(.system(size: 12.5)).foregroundStyle(Theme.dim)
            }
            .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// A light that glides over the green, so a slow step does not look stuck.
    private func shine(over width: CGFloat, now: Date) -> some View {
        let phase = now.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.2) / 2.2
        return LinearGradient(colors: [.white.opacity(0), .white.opacity(0.55), .white.opacity(0)], startPoint: .leading, endPoint: .trailing)
            .frame(width: 70)
            .offset(x: -70 + (width + 70) * phase)
    }

    private func result(of step: ScanStep) -> String {
        switch step {
        case .projects: counted(state.openWork.count + state.activeFolders.count, "task", "pekerjaan")
        case .sizes: state.cleanable.map { tr("\(ByteFormat.gigabytes($0)) can go", "\(ByteFormat.gigabytes($0)) bisa dihapus") } ?? " "
        case .apps: state.installed.map { counted($0.count, "app", "app") } ?? " "
        case .hiddenFolders: state.diskMap.map { ByteFormat.gigabytes($0.reduce(0) { $0 + $1.bytes }) } ?? " "
        }
    }
}

/// How far a step probably is, going by how long it took last time on this Mac.
private enum ScanPace {
    /// Slows down on the way and never says a step is done; only the step itself does.
    static func share(after seconds: TimeInterval, of step: ScanStep) -> Double {
        let known = UserDefaults.standard.double(forKey: key(step))
        return 0.94 * (1 - exp(-1.8 * max(seconds, 0) / max(known > 0 ? known : 8, 1)))
    }

    static func remember(_ seconds: TimeInterval, for step: ScanStep) { UserDefaults.standard.set(seconds, forKey: key(step)) }

    private static func key(_ step: ScanStep) -> String { "scanSeconds.\(step.rawValue)" }
}

/// The logo growing: trunk, one branch, the other branch, then the buds. A part turns solid when its step is done.
private struct GrowingTree: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let grown: Int

    var body: some View {
        TimelineView(.animation(paused: reduceMotion || grown >= ScanStep.allCases.count)) { timeline in
            // One run of sap along the growing part takes 1.4 seconds.
            let phase = reduceMotion ? 0.7 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
            Canvas { context, size in
                PruneMark.fit(&context, to: size)
                // Solid parts go on top, so a branch comes out from behind the trunk.
                for limb in PruneMark.limbs.dropFirst(grown) {
                    context.stroke(limb, with: .color(Theme.selected), style: PruneMark.stroke)
                }
                if grown < PruneMark.limbs.count {
                    let reach = 1 - pow(1 - min(phase / 0.75, 1), 2)
                    let fade = 1 - max(phase - 0.75, 0) / 0.25
                    context.stroke(PruneMark.limbs[grown].trimmedPath(from: 0, to: reach),
                                   with: .color(Theme.green.opacity(fade)), style: PruneMark.stroke)
                }
                for limb in PruneMark.limbs.prefix(grown) {
                    context.stroke(limb, with: .color(Theme.logo), style: PruneMark.stroke)
                }
                let buds = PruneMark.limbs.count
                let pulse = grown == buds ? 0.75 + 0.25 * sin(phase * 2 * .pi) : 1
                for bud in PruneMark.buds {
                    let color = grown > buds ? bud.color : grown == buds ? Theme.green : Theme.selected
                    context.fill(PruneMark.dot(bud.center, scale: pulse), with: .color(color))
                }
            }
        }
        .aspectRatio(PruneMark.aspect, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
