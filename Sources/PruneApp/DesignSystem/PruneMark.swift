import SwiftUI

/// The logo, drawn from the same coordinates as design/logo/prune-mark.svg.
struct PruneMark: View {
    static let aspect: CGFloat = 791 / 1198
    static let stroke = StrokeStyle(lineWidth: 80, lineJoin: .round)

    /// Trunk, right branch, left branch. Each runs the way it grows.
    static let limbs: [Path] = [
        Path {
            $0.move(to: CGPoint(x: 965, y: 1545))
            $0.addLine(to: CGPoint(x: 965, y: 495))
        },
        Path {
            $0.move(to: CGPoint(x: 965, y: 1165))
            $0.addCurve(to: CGPoint(x: 1050, y: 977), control1: CGPoint(x: 965, y: 1090), control2: CGPoint(x: 1000, y: 1027))
            $0.addLine(to: CGPoint(x: 1268, y: 760))
        },
        Path {
            $0.move(to: CGPoint(x: 965, y: 1400))
            $0.addCurve(to: CGPoint(x: 880, y: 1207), control1: CGPoint(x: 965, y: 1320), control2: CGPoint(x: 925, y: 1255))
            $0.addLine(to: CGPoint(x: 745, y: 1072))
            $0.addCurve(to: CGPoint(x: 665, y: 885), control1: CGPoint(x: 700, y: 1022), control2: CGPoint(x: 665, y: 960))
        },
    ]
    static let buds: [(center: CGPoint, color: Color)] = [
        (CGPoint(x: 1268, y: 760), Theme.logo), (CGPoint(x: 965, y: 495), Theme.green),
    ]

    /// Dressed up as a Christmas tree.
    var isTree = false

    var body: some View {
        Canvas { context, size in
            Self.fit(&context, to: size)
            for limb in Self.limbs { context.stroke(limb, with: .color(Theme.logo), style: Self.stroke) }
            for bud in Self.buds { context.fill(Self.dot(bud.center), with: .color(isTree ? Color(hex: 0xD93A3F) : bud.color)) }
        }
        .aspectRatio(Self.aspect, contentMode: .fit)
        .overlay(alignment: .top) { if isTree { TreeStar().fill(Color(hex: 0xF2B63C)).frame(width: 13, height: 13).offset(x: -1, y: -4) } }
        .accessibilityHidden(true)
    }

    static func fit(_ context: inout GraphicsContext, to size: CGSize) {
        context.scaleBy(x: size.width / 791, y: size.height / 1198)
        context.translateBy(x: -605, y: -367)
    }

    static func dot(_ center: CGPoint, scale: CGFloat = 1) -> Path {
        let radius = 108 * scale
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}
