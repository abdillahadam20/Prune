import PruneCore
import SwiftUI

struct MemorySample: Equatable {
    let date: Date
    let used: Int64
}

struct CPUSample: Equatable {
    let date: Date
    let load: Double
}

/// Memory over the last five minutes. The line starts where Prune started watching.
struct MemoryChart: View {
    static let window: TimeInterval = 5 * 60
    let samples: [MemorySample]
    let total: Int64

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .trailing) {
                ForEach([1.0, 0.5, 0.0], id: \.self) { share in
                    Text(ByteFormat.memory(Int64(Double(total) * share), digits: 0, unit: false))
                        .frame(height: 0)
                    if share > 0 { Spacer(minLength: 0) }
                }
            }
            .frame(width: 20, height: 150, alignment: .trailing)
            VStack(spacing: 12) {
                plot.frame(height: 150)
                HStack {
                    Text(tr("5 minutes ago", "5 menit lalu"))
                    Spacer()
                    Text(tr("now, in GB", "sekarang, dalam GB"))
                }
            }
        }
        .font(.system(size: 12)).foregroundStyle(Theme.dim)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Memory over the last five minutes", "Grafik memori lima menit terakhir"))
    }

    private var plot: some View {
        GeometryReader { box in
            let points = points(in: box.size)
            ForEach(0..<3) { line in
                Rectangle().fill(Theme.line).frame(height: 1).offset(y: box.size.height * CGFloat(line) / 2)
            }
            if let first = points.first, let last = points.last {
                Path { path in
                    path.addLines(points)
                    path.addLine(to: CGPoint(x: last.x, y: box.size.height))
                    path.addLine(to: CGPoint(x: first.x, y: box.size.height))
                }
                .fill(Theme.ink.opacity(0.07))
                Path { $0.addLines(points) }.stroke(Theme.ink, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                Circle().fill(Theme.ink).frame(width: 9, height: 9).position(last)
            }
        }
    }

    private func points(in size: CGSize) -> [CGPoint] {
        guard let now = samples.last?.date, total > 0 else { return [] }
        return samples.map { sample in
            let x = 1 - now.timeIntervalSince(sample.date) / Self.window
            return CGPoint(x: size.width * max(x, 0), y: size.height * (1 - min(Double(sample.used) / Double(total), 1)))
        }
    }
}
