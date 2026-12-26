import SwiftUI

/// What happens to the numbers when the user goes on. Sits right of a list.
struct SidePanel<Extra: View>: View {
    @Environment(\.layout) private var layout
    struct Line: Identifiable {
        let id: String
        let color: Color
        let value: String
    }

    let title: String
    let headline: String
    let caption: String
    let bar: [(share: Double, color: Color)]
    let lines: [Line]
    var note: String? = nil
    @ViewBuilder var extra: Extra

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text(headline)
                .font(.system(size: 34, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.top, 4)
            Text(caption)
                .font(.system(size: 13)).foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 4)
            barView.padding(.top, 16)
            if !lines.isEmpty { linesView.padding(.top, 18) }
            if let note {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.accent)
                    Text(note)
                        .font(.system(size: 13)).foregroundStyle(Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 14)
            }
            extra
        }
        .padding(24)
        .frame(maxWidth: layout.isCompact ? .infinity : 332, alignment: .topLeading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 16))
        .glassEdge(radius: 16)
    }

    private var barView: some View {
        let parts = bar.filter { $0.share > 0 }
        let total = parts.reduce(0) { $0 + $1.share }
        return GeometryReader { box in
            let room = max(box.size.width - CGFloat(max(parts.count - 1, 0)) * 3, 0)
            HStack(spacing: 3) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, part in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(part.color)
                        .frame(width: total > 0 ? room * part.share / total : 0)
                }
            }
        }
        .frame(height: 40)
        .accessibilityHidden(true)
    }

    private var linesView: some View {
        VStack(spacing: 0) {
            ForEach(Array(lines.prefix(6))) { line in
                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(line.color)
                            .frame(width: 10, height: 10)
                        Text(line.id)
                            .font(.system(size: 13.5)).foregroundStyle(Theme.ink).lineLimit(1)
                        Spacer(minLength: 8)
                        Text(line.value)
                            .font(.system(size: 13.5, weight: .medium)).foregroundStyle(Theme.ink)
                            .monospacedDigit()
                    }
                    .frame(height: 34)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
    }
}

extension SidePanel where Extra == EmptyView {
    init(title: String, headline: String, caption: String,
         bar: [(share: Double, color: Color)], lines: [Line], note: String? = nil) {
        self.title = title
        self.headline = headline
        self.caption = caption
        self.bar = bar
        self.lines = lines
        self.note = note
        self.extra = EmptyView()
    }
}

struct SplitView<Left: View, Right: View>: View {
    @Environment(\.layout) private var layout
    let left: Left
    let right: Right

    init(@ViewBuilder left: () -> Left, @ViewBuilder right: () -> Right) {
        self.left = left()
        self.right = right()
    }

    var body: some View {
        Group {
            if layout.isCompact {
                VStack(alignment: .leading, spacing: 40) {
                    left.frame(maxWidth: .infinity, alignment: .topLeading)
                    right.frame(maxWidth: .infinity, alignment: .topLeading)
                }
            } else {
                HStack(alignment: .top, spacing: 40) {
                    left.frame(maxWidth: .infinity, alignment: .topLeading)
                    right.frame(width: 332, alignment: .topLeading)
                }
            }
        }
    }
}
