import PruneCore
import SwiftUI

/// One commit. With a second line on a single branch, on one line when all branches are shown together.
struct HistoryRow: View {
    struct Content: Identifiable, Sendable {
        let commit: Commit
        let graph: CommitGraph.Row
        /// Only on this Mac.
        var isUnpushed = false
        var id: String { commit.hash }
        var isMerge: Bool { commit.parents.count > 1 }
        /// Lanes this row needs.
        var width: Int { ([graph.lane] + graph.incoming + graph.passing + graph.outgoing).max()! + 1 }
    }

    @Environment(\.layout) private var layout
    let content: Content
    let lanes: Int
    let time: String
    /// The branch the folder is on, marked in the list.
    var here: String?
    /// Set when one branch is shown: its colour. The time then goes under the title.
    var tint: Color?
    let isSelected: Bool
    let action: () -> Void

    private var isQuiet: Bool { tint == nil && content.isMerge }
    private var height: CGFloat { tint != nil ? 60 : isQuiet ? 34 : 46 }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                GraphCell(row: content.graph, lanes: lanes, height: height, tint: tint, isHollow: content.isUnpushed, isSmall: isQuiet)
                if isQuiet {
                    Image(systemName: "arrow.triangle.merge").font(.system(size: 12)).foregroundStyle(Theme.faint).frame(width: 26)
                } else {
                    Avatar(name: content.commit.author)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(content.commit.subject)
                            .font(.system(size: isQuiet ? 13 : 14, weight: isSelected ? .semibold : isQuiet ? .regular : .medium))
                            .foregroundStyle(isQuiet ? Theme.dim : Theme.ink).lineLimit(1)
                            .layoutPriority(1)
                        RefTags(refs: refs, shown: 1, tint: tint ?? GraphCell.color(content.graph.lane), here: here, isShort: layout.isCompact)
                    }
                    if tint != nil { Text(time).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if tint == nil {
                    Text(time).font(.system(size: 12.5)).foregroundStyle(Theme.dim).monospacedDigit().lineLimit(1).fixedSize()
                }
            }
            .padding(.horizontal, 12)
            .frame(height: height)
            .background(isSelected ? Theme.selected.opacity(0.75) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(content.commit.subject + "\n" + content.commit.author + (content.isUnpushed ? "\n" + tr("Not pushed yet", "Belum di-push") : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The branch list already names the branches when one of them is shown.
    private var refs: [Commit.Ref] {
        let refs = content.commit.refs.filter { tint == nil || $0.kind == .tag }
        func rank(_ ref: Commit.Ref) -> Int { ref.kind == .branch ? (ref.name == here ? 0 : 1) : ref.kind == .tag ? 2 : 3 }
        return (0...3).flatMap { wanted in refs.filter { rank($0) == wanted } }
    }
}

/// The initials of a person, always in the same colour.
struct Avatar: View {
    let name: String

    var body: some View {
        Text(initials).font(.system(size: 10.5, weight: .bold)).foregroundStyle(color)
            .frame(width: 26, height: 26)
            .background(Theme.surface, in: Circle())
            .overlay { Circle().fill(color.opacity(0.13)) }
            .accessibilityLabel(name)
    }

    private var initials: String {
        String(name.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).prefix(2).compactMap(\.first)).uppercased()
    }

    private var color: Color {
        // Swift's own hash changes with every start of the app.
        let colors = [Theme.accent, Theme.violet, Theme.blue, Theme.amber]
        return colors[Int(name.unicodeScalars.reduce(UInt32(7)) { $0 &* 31 &+ $1.value } % UInt32(colors.count))]
    }
}

/// The part of the branch lines that belongs to one row. Rows touch, so the lines join up.
struct GraphCell: View {
    /// Projects with more parallel branches than this are cut off at the right.
    static let mostLanes = 8
    nonisolated static let step: CGFloat = 14
    nonisolated private static let colors = [Theme.blue, Theme.green, Theme.violet, Theme.amber, Theme.red]

    let row: CommitGraph.Row
    let lanes: Int
    let height: CGFloat
    /// The first lane's colour, when one branch is shown.
    var tint: Color?
    var isHollow = false
    var isSmall = false

    nonisolated static func color(_ lane: Int) -> Color { colors[lane % colors.count] }

    var body: some View {
        Canvas { [tint, isHollow, isSmall, row] canvas, size in
            let middle = size.height / 2
            func x(_ lane: Int) -> CGFloat { (CGFloat(lane) + 0.5) * Self.step }
            func color(_ lane: Int) -> Color { lane == 0 ? tint ?? Self.color(0) : Self.color(lane) }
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
            let radius: CGFloat = isSmall ? 3.5 : 5
            let circle = Path(ellipseIn: CGRect(x: dot.x - radius, y: dot.y - radius, width: radius * 2, height: radius * 2))
            canvas.fill(circle, with: .color(isHollow ? Theme.surface : color(row.lane)))
            if isHollow { canvas.stroke(circle, with: .color(color(row.lane)), lineWidth: 2) }
        }
        .frame(width: CGFloat(lanes) * Self.step, height: height)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The branch lines that run past a day's heading.
struct GraphGap: View {
    let through: [Int]
    let lanes: Int

    var body: some View {
        Canvas { [through] canvas, size in
            for lane in through {
                let x = (CGFloat(lane) + 0.5) * GraphCell.step
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                canvas.stroke(path, with: .color(GraphCell.color(lane)), lineWidth: 2)
            }
        }
        .frame(width: CGFloat(lanes) * GraphCell.step)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Branch and tag names on a commit.
struct RefTags: View {
    let refs: [Commit.Ref]
    /// The rest become a number.
    let shown: Int
    /// The colour of the branch line they sit on.
    var tint = Theme.accent
    var here: String?
    /// Leaves more of a narrow row to the commit's title.
    var isShort = false

    var body: some View {
        ForEach(refs.prefix(shown), id: \.self) { ref in
            let isHere = ref.kind == .branch && ref.name == here
            let color = ref.kind == .tag ? Theme.amber : ref.kind == .remote ? Theme.dim : tint
            HStack(spacing: 4) {
                Image(systemName: ref.kind == .tag ? "tag" : ref.kind == .remote ? "cloud" : "arrow.triangle.branch")
                    .font(.system(size: 9, weight: .semibold))
                Text(shortened(ref.name) + (isHere && !isShort ? tr(", you are here", ", kamu di sini") : ""))
                    .font(.system(size: 11.5, weight: .semibold)).lineLimit(1)
            }
            .foregroundStyle(isHere ? Theme.surface : color)
            .padding(.horizontal, 7).frame(height: 20)
            .background(color.opacity(isHere ? 1 : 0.12), in: RoundedRectangle(cornerRadius: 5))
            .fixedSize()
            .help(ref.name + (isHere ? tr(", you are here", ", kamu di sini") : ""))
        }
        if refs.count > shown {
            Text("+\(refs.count - shown)").font(.system(size: 11.5, weight: .medium)).foregroundStyle(Theme.dim)
                .fixedSize()
                .help(refs.dropFirst(shown).map(\.name).joined(separator: ", "))
        }
    }

    /// Both ends of a long name, shortened here because a fixed frame leaves a gap behind the tag.
    private func shortened(_ name: String) -> String {
        let most = isShort ? 14 : 22
        guard name.count > most else { return name }
        return name.prefix(most / 2 - 1) + "…" + name.suffix(most / 2)
    }
}
