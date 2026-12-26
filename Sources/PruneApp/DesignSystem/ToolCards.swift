import SwiftUI

/// A row of large buttons at the top of a screen. One is selected.
struct ToolCard<ID: Hashable>: Identifiable {
    let id: ID
    let symbol: String
    let title: String
    let note: String
    var value: String? = nil
    var isEnabled = true
    var tourStop: TourStop? = nil
}

struct ToolCards<ID: Hashable>: View {
    @Environment(\.layout) private var layout
    let cards: [ToolCard<ID>]
    @Binding var selection: ID

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(cards) { card in
                ToolCardView(card: card, isSelected: selection == card.id,
                             height: layout.isCompact ? 92 : 104) {
                    selection = card.id
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct ToolCardView<ID: Hashable>: View {
    let card: ToolCard<ID>
    let isSelected: Bool
    let height: CGFloat
    let select: () -> Void
    @State private var isHovered = false

    private var isActive: Bool { isSelected && card.isEnabled }
    private var titleColor: Color {
        if !card.isEnabled { return Theme.faint }
        return isSelected ? .white : Theme.ink
    }
    private var noteColor: Color {
        if !card.isEnabled { return Theme.faint }
        return isSelected ? .white.opacity(0.8) : Theme.dim
    }
    private var background: Color {
        if !card.isEnabled { return Theme.rail }
        if isSelected { return Theme.brand }
        return isHovered ? Theme.selected : Theme.rail
    }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: select) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: card.symbol)
                            .font(.system(size: 19))
                            .foregroundStyle(titleColor)
                        Spacer(minLength: 0)
                        if let value = card.value {
                            Text(value)
                                .font(.system(size: 21, weight: .bold))
                                .foregroundStyle(titleColor)
                                .lineLimit(1).minimumScaleFactor(0.7)
                        }
                    }
                    Spacer(minLength: 0)
                    Text(card.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(titleColor)
                        .lineLimit(1)
                    Text(card.note)
                        .font(.system(size: 12.5))
                        .foregroundStyle(noteColor)
                        .lineLimit(1)
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: height)
                .background(background, in: RoundedRectangle(cornerRadius: 13))
                .glassEdge(radius: 13)
                .contentShape(RoundedRectangle(cornerRadius: 13))
            }
            .buttonStyle(RowStyle())
            .tourStop(card.tourStop)
            .disabled(!card.isEnabled)
            .onHover { isHovered = $0 && card.isEnabled }
            .accessibilityAddTraits(isSelected ? .isSelected : [])

            ZStack(alignment: .topLeading) {
                Color.clear.frame(height: 9)
                if isActive {
                    DownTriangle().fill(Theme.brand)
                        .frame(width: 18, height: 9)
                        .padding(.leading, 24)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }
}

private struct DownTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
