import PruneCore
import SwiftUI

struct HistoryRow: View {
    struct Content: Identifiable, Sendable {
        let commit: Commit
        let graph: CommitGraph.Row
        var id: String { commit.hash }
        /// Lanes this row needs.
        var width: Int { ([graph.lane] + graph.incoming + graph.passing + graph.outgoing).max()! + 1 }
    }

    let content: Content
    let lanes: Int
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                GraphCell(row: content.graph, lanes: lanes)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        RefTags(refs: content.commit.refs, shown: 1)
                        Text(content.commit.subject).font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(Theme.ink).lineLimit(1).layoutPriority(1)
                    }
                    Text(content.commit.author + ", " + ago(content.commit.date))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .frame(height: GraphCell.height)
            .background(isSelected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// The part of the branch lines that belongs to one row. Rows touch, so the lines join up.
struct GraphCell: View {
    static let height: CGFloat = 48
    /// Projects with more parallel branches than this are cut off at the right.
    static let mostLanes = 8
    nonisolated private static let step: CGFloat = 14
    nonisolated private static let colors = [Theme.green, Theme.blue, Theme.violet, Theme.amber, Theme.red]

    let row: CommitGraph.Row
    let lanes: Int

    var body: some View {
        Canvas { canvas, size in
            let middle = size.height / 2
            func x(_ lane: Int) -> CGFloat { (CGFloat(lane) + 0.5) * Self.step }
            func color(_ lane: Int) -> Color { Self.colors[lane % Self.colors.count] }
            func line(_ from: CGPoint, _ to: CGPoint, _ lane: Int) {
                var path = Path()
                path.move(to: from)
                path.addCurve(to: to, control1: CGPoint(x: from.x, y: (from.y + to.y) / 2), control2: CGPoint(x: to.x, y: (from.y + to.y) / 2))
                canvas.stroke(path, with: .color(color(lane)), lineWidth: 2)
            }
            let dot = CGPoint(x: x(row.lane), y: middle)
            for lane in row.passing { line(CGPoint(x: x(lane), y: 0), CGPoint(x: x(lane), y: size.height), lane) }
            for lane in row.incoming { line(CGPoint(x: x(lane), y: 0), dot, lane) }
            for lane in row.outgoing { line(dot, CGPoint(x: x(lane), y: size.height), lane) }
            let circle = Path(ellipseIn: CGRect(x: dot.x - 4.5, y: dot.y - 4.5, width: 9, height: 9))
            canvas.fill(circle, with: .color(color(row.lane)))
        }
        .frame(width: CGFloat(lanes) * Self.step, height: Self.height)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Branch and tag names on a commit.
struct RefTags: View {
    let refs: [Commit.Ref]
    /// The rest become a number.
    let shown: Int

    var body: some View {
        ForEach(refs.prefix(shown), id: \.self) { ref in
            HStack(spacing: 4) {
                Image(systemName: ref.kind == .tag ? "tag" : ref.kind == .remote ? "cloud" : "arrow.triangle.branch")
                    .font(.system(size: 9, weight: .semibold))
                Text(shortened(ref.name)).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(ref.kind == .tag ? Theme.amber : ref.kind == .remote ? Theme.dim : Theme.brand)
            .padding(.horizontal, 7).frame(height: 20)
            .background((ref.kind == .tag ? Theme.amber : ref.kind == .remote ? Theme.dim : Theme.brand).opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
            .fixedSize()
            .help(ref.name)
        }
        if refs.count > shown {
            Text("+\(refs.count - shown)").font(.system(size: 11.5, weight: .medium)).foregroundStyle(Theme.dim)
                .help(refs.dropFirst(shown).map(\.name).joined(separator: ", "))
        }
    }

    /// Both ends of a long name, shortened here because a fixed frame leaves a gap behind the tag.
    private func shortened(_ name: String) -> String {
        guard name.count > 26 else { return name }
        return name.prefix(12) + "…" + name.suffix(13)
    }
}
