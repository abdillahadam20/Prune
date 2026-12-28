import SwiftUI

/// Goes up beside the growing tree while a scan runs around New Year, with a few more once it is done.
struct ScanFireworks: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let isDone: Bool
    @State private var began = Date()
    @State private var finished: Date?

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                // Without motion, three bursts that hang still.
                let now = reduceMotion ? began.addingTimeInterval(2.2) : timeline.date
                for shot in 0..<4 { draw(shot, after: now.timeIntervalSince(began) - Double(shot) * 0.55, context, size) }
                guard let finished, !reduceMotion else { return }
                for shot in 4..<9 { draw(shot, after: now.timeIntervalSince(finished) - Double(shot - 4) * 0.16, context, size) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: isDone, initial: true) { _, isDone in finished = isDone ? Date() : nil }
    }

    private static let colors = [0xF2A516, 0xF0624D, 0x3DBB74, 0x4C93F0, 0xA26BF0].map { Color(hex: $0) }
    private static let period = 2.4, climb = 0.28

    /// One rocket after another: it climbs, bursts, and its sparks sink and fade.
    private func draw(_ shot: Int, after seconds: Double, _ context: GraphicsContext, _ size: CGSize) {
        guard seconds >= 0 else { return }
        let round = Int(seconds / Self.period), phase = seconds / Self.period - Double(round)
        // The same numbers for the whole flight, others for the next one.
        func chance(_ salt: Int) -> Double {
            let value = sin(Double(shot * 127 + round * 311 + salt * 74) + 1) * 43758.5453
            return value - value.rounded(.down)
        }
        let radius = size.height * (0.2 + 0.14 * chance(1))
        let lane = (Double(shot % 4) + 0.2 + 0.6 * chance(2)) / 4
        let top = CGPoint(x: radius + lane * max(size.width - 2 * radius, 0), y: radius + chance(3) * size.height * 0.22)
        let color = Self.colors[(shot + round) % Self.colors.count]

        if phase < Self.climb {
            let left = pow(1 - phase / Self.climb, 2), y = top.y + (size.height - top.y) * left
            var trail = Path()
            trail.move(to: CGPoint(x: top.x, y: y))
            trail.addLine(to: CGPoint(x: top.x, y: min(y + 4 + 16 * left, size.height)))
            context.stroke(trail, with: .color(color.opacity(0.8)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            return
        }
        let age = (phase - Self.climb) / (1 - Self.climb), fade = 1 - age * age
        for spark in 0..<18 {
            let angle = Double(spark) * .pi / 9, reach = radius * (spark.isMultiple(of: 2) ? 1 : 0.66)
            func place(_ age: Double) -> CGPoint {
                let far = reach * (1 - pow(1 - age, 3))
                return CGPoint(x: top.x + cos(angle) * far, y: top.y + sin(angle) * far + size.height * 0.14 * age * age)
            }
            var line = Path()
            line.move(to: place(max(age - 0.16, 0)))
            line.addLine(to: place(age))
            context.stroke(line, with: .color(color.opacity(fade)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
        }
    }
}
