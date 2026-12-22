import PruneCore
import SwiftUI

/// Takes the place of the score while the whole system is scanned.
struct ScanSection: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        let done = state.scanStep?.rawValue ?? ScanStep.allCases.count
        VStack(alignment: .leading, spacing: 26) {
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
            HStack(alignment: .top, spacing: 3) {
                ForEach(ScanStep.allCases, id: \.self) { step in
                    part(step, isDone: step.rawValue < done, isActive: step == state.scanStep)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func part(_ step: ScanStep, isDone: Bool, isActive: Bool) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Capsule().fill(isDone ? Theme.green : isActive ? Theme.green.opacity(0.4) : Theme.selected.opacity(0.6)).frame(height: 6)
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

    private func result(of step: ScanStep) -> String {
        switch step {
        case .projects: counted(state.openWork.count + state.activeFolders.count, "task", "pekerjaan")
        case .sizes: state.cleanable.map { tr("\(ByteFormat.gigabytes($0)) can go", "\(ByteFormat.gigabytes($0)) bisa dihapus") } ?? " "
        case .apps: state.installed.map { counted($0.count, "app", "app") } ?? " "
        case .hiddenFolders: state.diskMap.map { ByteFormat.gigabytes($0.reduce(0) { $0 + $1.bytes }) } ?? " "
        }
    }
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
