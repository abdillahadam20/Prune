import SwiftUI

/// The logo, drawn from the same coordinates as design/logo/prune-mark.svg.
struct PruneMark: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 791, y: size.height / 1198)
            context.translateBy(x: -605, y: -367)
            var branches = Path()
            branches.move(to: CGPoint(x: 965, y: 495))
            branches.addLine(to: CGPoint(x: 965, y: 1545))
            branches.move(to: CGPoint(x: 965, y: 1165))
            branches.addCurve(to: CGPoint(x: 1050, y: 977), control1: CGPoint(x: 965, y: 1090), control2: CGPoint(x: 1000, y: 1027))
            branches.addLine(to: CGPoint(x: 1268, y: 760))
            branches.move(to: CGPoint(x: 665, y: 885))
            branches.addCurve(to: CGPoint(x: 745, y: 1072), control1: CGPoint(x: 665, y: 960), control2: CGPoint(x: 700, y: 1022))
            branches.addLine(to: CGPoint(x: 880, y: 1207))
            branches.addCurve(to: CGPoint(x: 965, y: 1400), control1: CGPoint(x: 925, y: 1255), control2: CGPoint(x: 965, y: 1320))
            context.stroke(branches, with: .color(Theme.logo), style: StrokeStyle(lineWidth: 80, lineJoin: .round))
            context.fill(dot(x: 1268, y: 760), with: .color(Theme.logo))
            context.fill(dot(x: 965, y: 495), with: .color(Theme.green))
        }
        .aspectRatio(791 / 1198, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func dot(x: CGFloat, y: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - 108, y: y - 108, width: 216, height: 216))
    }
}
