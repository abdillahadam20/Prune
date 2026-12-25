import PruneCore
import SwiftUI

/// Everything Prune wears around Christmas and New Year. None of it can be clicked or is read aloud.
private extension View {
    func isDecoration() -> some View { allowsHitTesting(false).accessibilityHidden(true) }
}

/// Snow on white needs an edge to be seen.
private let snowEdge = Color(light: 0xBCCFDC, dark: 0xFFFFFF)

/// A string of lights along the lower edge of the notch.
struct NotchLights: View {
    static let height: CGFloat = 78
    let season: Season

    var body: some View {
        Canvas { context, size in
            let colors: [Color] = season == .christmas
                ? [Color(hex: 0xE5484D), Color(hex: 0xF2B63C), Color(hex: 0x3DBB74), Color(hex: 0x4C93F0)]
                : [Color(hex: 0xF2B63C), Color(hex: 0xFFE3A1)]
            let loops = 6, left: CGFloat = 34, step = (size.width - 2 * left) / CGFloat(loops)
            var bulb = 0
            for loop in 0..<loops {
                let start = CGPoint(x: left + CGFloat(loop) * step, y: 46)
                var wire = Path()
                wire.move(to: start)
                wire.addQuadCurve(to: CGPoint(x: start.x + step, y: 46), control: CGPoint(x: start.x + step / 2, y: 60))
                context.stroke(wire, with: .color(Theme.logo.opacity(0.75)), lineWidth: 1.2)
                for place in [0.2, 0.5, 0.8] as [CGFloat] {
                    let x = start.x + place * step, y = 46 + 28 * place * (1 - place)
                    let color = colors[bulb % colors.count]
                    bulb += 1
                    context.fill(Path(ellipseIn: CGRect(x: x - 7, y: y - 4, width: 14, height: 16)), with: .color(color.opacity(0.22)))
                    context.fill(Path(CGRect(x: x - 1.5, y: y - 1, width: 3, height: 3)), with: .color(Theme.logo))
                    context.fill(Path(ellipseIn: CGRect(x: x - 3, y: y + 1, width: 6, height: 9)), with: .color(color))
                }
            }
        }
        .frame(height: Self.height)
        .isDecoration()
    }
}

/// On the first digit of the score, a little askew.
struct ScoreHat: View {
    let season: Season

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 84)
            if season == .christmas { Self.santa(context) } else { Self.party(context) }
        }
        .rotationEffect(.degrees(-16))
        .isDecoration()
    }

    private static func santa(_ context: GraphicsContext) {
        var cone = Path()
        cone.move(to: CGPoint(x: 82, y: 66))
        cone.addCurve(to: CGPoint(x: 48, y: 8), control1: CGPoint(x: 78, y: 40), control2: CGPoint(x: 68, y: 12))
        cone.addCurve(to: CGPoint(x: 8, y: 40), control1: CGPoint(x: 26, y: 4), control2: CGPoint(x: 10, y: 20))
        cone.addCurve(to: CGPoint(x: 28, y: 34), control1: CGPoint(x: 14, y: 38), control2: CGPoint(x: 22, y: 32))
        cone.addCurve(to: CGPoint(x: 18, y: 66), control1: CGPoint(x: 22, y: 42), control2: CGPoint(x: 18, y: 54))
        cone.closeSubpath()
        context.fill(cone, with: .color(Color(hex: 0xD93A3F)))
        var fold = Path()
        fold.move(to: CGPoint(x: 28, y: 34))
        fold.addCurve(to: CGPoint(x: 48, y: 25), control1: CGPoint(x: 34, y: 28), control2: CGPoint(x: 40, y: 25))
        context.stroke(fold, with: .color(Color(hex: 0xA3262C)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        for fur in [Path(roundedRect: CGRect(x: 8, y: 58, width: 84, height: 21), cornerRadius: 10.5),
                    Path(ellipseIn: CGRect(x: 1, y: 36, width: 18, height: 18))] {
            context.fill(fur, with: .color(.white))
            context.stroke(fur, with: .color(snowEdge), lineWidth: 1.6)
        }
    }

    private static func party(_ context: GraphicsContext) {
        var cone = Path()
        cone.move(to: CGPoint(x: 50, y: 10))
        cone.addLine(to: CGPoint(x: 80, y: 72))
        cone.addQuadCurve(to: CGPoint(x: 20, y: 72), control: CGPoint(x: 50, y: 84))
        cone.closeSubpath()
        context.fill(cone, with: .color(Color(hex: 0xF2B63C)))
        var inside = context
        inside.clip(to: cone)
        for y in [26, 46, 66] as [CGFloat] {
            var stripe = Path()
            stripe.move(to: CGPoint(x: 10, y: y + 12))
            stripe.addLine(to: CGPoint(x: 90, y: y - 12))
            inside.stroke(stripe, with: .color(Color(hex: 0xC4432B)), lineWidth: 6)
        }
        for angle in stride(from: 0.0, to: 2 * .pi, by: .pi / 4) {
            var ray = Path()
            ray.move(to: CGPoint(x: 50, y: 11))
            ray.addLine(to: CGPoint(x: 50 + cos(angle) * 11, y: 11 + sin(angle) * 11))
            context.stroke(ray, with: .color(Color(hex: 0xC4432B)), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
        }
    }
}

/// Snow that settled at the foot of the score.
struct SnowDrift: View {
    var body: some View {
        Canvas { context, size in
            let width = size.width, height = size.height - 1
            var drift = Path()
            drift.move(to: CGPoint(x: 0, y: height))
            drift.addCurve(to: CGPoint(x: width * 0.36, y: height * 0.35), control1: CGPoint(x: width * 0.1, y: height * 0.9), control2: CGPoint(x: width * 0.2, y: height * 0.1))
            drift.addCurve(to: CGPoint(x: width * 0.72, y: height * 0.3), control1: CGPoint(x: width * 0.48, y: height * 0.6), control2: CGPoint(x: width * 0.58, y: 0))
            drift.addCurve(to: CGPoint(x: width, y: height), control1: CGPoint(x: width * 0.84, y: height * 0.5), control2: CGPoint(x: width * 0.92, y: height * 0.95))
            drift.closeSubpath()
            context.fill(drift, with: .color(.white))
            context.stroke(drift, with: .color(snowEdge), lineWidth: 1.2)
        }
        .isDecoration()
    }
}

/// Along the top of the green card.
struct SnowCap: View {
    var body: some View {
        Canvas { context, size in
            let width = size.width - 1
            var cap = Path()
            cap.move(to: CGPoint(x: 1, y: 15))
            cap.addQuadCurve(to: CGPoint(x: 18, y: 1), control: CGPoint(x: 1, y: 1))
            cap.addLine(to: CGPoint(x: width - 18, y: 1))
            cap.addQuadCurve(to: CGPoint(x: width, y: 15), control: CGPoint(x: width, y: 1))
            let bumps: [(width: CGFloat, depth: CGFloat)] = [(46, 11), (62, 17), (38, 9), (74, 14), (52, 20)]
            var x = width, index = 0
            while x > 1 {
                let bump = bumps[index % bumps.count]
                // A last sliver would hang down like a tooth.
                let next = x - bump.width < 30 ? 1 : x - bump.width
                cap.addQuadCurve(to: CGPoint(x: next, y: 12), control: CGPoint(x: (x + next) / 2, y: 12 + bump.depth))
                x = next
                index += 1
            }
            cap.closeSubpath()
            context.fill(cap, with: .color(.white))
            context.stroke(cap, with: .color(snowEdge), lineWidth: 1)
        }
        .frame(height: 32)
        .isDecoration()
    }
}

/// On the green card, in the room its words leave free.
struct CardFireworks: View {
    var body: some View {
        Canvas { context, size in
            burst(context, at: CGPoint(x: size.width / 2, y: 38), radius: 20, color: .white)
            guard size.width > 700 else { return }
            burst(context, at: CGPoint(x: size.width - 216, y: 76), radius: 32, color: Color(hex: 0xFFD36B))
            burst(context, at: CGPoint(x: size.width - 90, y: 92), radius: 20, color: Color(hex: 0xFF9C7A))
        }
        .isDecoration()
    }

    private func burst(_ context: GraphicsContext, at center: CGPoint, radius: CGFloat, color: Color) {
        for index in 0..<18 {
            let angle = Double(index) / 18 * 2 * .pi, length = radius * (index.isMultiple(of: 2) ? 1 : 0.7)
            func point(_ distance: CGFloat) -> CGPoint { CGPoint(x: center.x + cos(angle) * distance, y: center.y + sin(angle) * distance) }
            var ray = Path()
            ray.move(to: point(radius * 0.4))
            ray.addLine(to: point(length))
            context.stroke(ray, with: .color(color.opacity(0.9)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            let spark = point(length + 6)
            context.fill(Path(ellipseIn: CGRect(x: spark.x - 1.5, y: spark.y - 1.5, width: 3, height: 3)), with: .color(color))
        }
    }
}

/// A gold star for the top of the logo.
struct TreeStar: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for index in 0..<10 {
            let angle = Double(index) * .pi / 5 - .pi / 2, reach = rect.width / (index.isMultiple(of: 2) ? 2 : 4.6)
            let point = CGPoint(x: rect.midX + cos(angle) * reach, y: rect.midY + sin(angle) * reach)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: Falling snow

private struct DryPlaces: PreferenceKey {
    static let defaultValue: [Anchor<CGRect>] = []
    static func reduce(value: inout [Anchor<CGRect>], nextValue: () -> [Anchor<CGRect>]) { value += nextValue() }
}

extension View {
    /// Snow fades away before it reaches this, so words stay easy to read.
    func staysDry() -> some View { anchorPreference(key: DryPlaces.self, value: .bounds) { [$0] } }

    /// Snow behind the view, for those who have the holiday look on.
    func snows(_ isSnowing: Bool) -> some View {
        backgroundPreferenceValue(DryPlaces.self) { places in
            if isSnowing {
                GeometryReader { box in
                    // The snow reaches past the view: to the sides of the window, up to the bar and down to the cards.
                    let margin = CGSize(width: 40, height: 26)
                    FallingSnow(dry: places.map { box[$0].offsetBy(dx: margin.width, dy: margin.height).insetBy(dx: -8, dy: -4) })
                        .frame(width: box.size.width + 2 * margin.width, height: box.size.height + 2 * margin.height)
                        .offset(x: -margin.width, y: -margin.height)
                }
            }
        }
    }
}

/// Drawn once and then moved by macOS itself, so Prune has no work with it while it falls.
private struct FallingSnow: NSViewRepresentable {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var window
    @Environment(\.colorScheme) private var scheme
    let dry: [CGRect]

    func makeNSView(context: Context) -> SnowView { SnowView() }

    func updateNSView(_ view: SnowView, context: Context) {
        view.show(dry: dry, isDark: scheme == .dark)
        // Only while someone uses Prune: it rests behind other apps.
        view.isFalling = !reduceMotion && window != .inactive
    }
}

final class SnowView: NSView {
    private struct Flake {
        let x, y, radius, opacity: Double
        let isStar: Bool
    }

    /// Points a second. The near flakes fall faster.
    private static let speeds = [10.0, 15, 21]
    /// The same flakes every time, one list for each speed.
    private static let flakes: [[Flake]] = {
        var seed = 23.0
        func next() -> Double {
            seed = (seed * 16807).truncatingRemainder(dividingBy: 2_147_483_647)
            return seed / 2_147_483_647
        }
        return speeds.indices.map { _ in
            (0..<57).map { Flake(x: next(), y: next(), radius: 1.4 + next() * 2.2, opacity: 0.4 + next() * 0.5, isStar: $0.isMultiple(of: 5)) }
        }
    }()

    private let sky = CALayer()
    private let sheets = SnowView.speeds.map { _ in CALayer() }
    private var dry: [CGRect] = []
    private var isDark = false
    private var drawn = CGSize.zero

    var isFalling = false {
        didSet {
            guard isFalling != oldValue else { return }
            // Stops the clock of the snow and later lets it go on from the same moment.
            let now = CACurrentMediaTime()
            if isFalling {
                let stopped = sky.timeOffset
                sky.speed = 1
                sky.timeOffset = 0
                sky.beginTime = 0
                sky.beginTime = sky.convertTime(now, from: nil) - stopped
            } else {
                let stopped = sky.convertTime(now, from: nil)
                sky.speed = 0
                sky.timeOffset = stopped
            }
        }
    }

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        sky.masksToBounds = true
        sky.speed = 0
        sheets.forEach(sky.addSublayer)
        layer?.addSublayer(sky)
    }

    @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func show(dry: [CGRect], isDark: Bool) {
        if isDark != self.isDark {
            self.isDark = isDark
            drawSnow()
        }
        // The words change every few seconds. That must not start the fall again.
        if dry != self.dry {
            self.dry = dry
            drawOpenSky()
        }
    }

    override func layout() {
        super.layout()
        guard bounds.size != drawn else { return }
        drawn = bounds.size
        drawSnow()
        drawOpenSky()
    }

    private func drawSnow() {
        let size = drawn
        guard size.width > 1, size.height > 1 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        sky.frame = CGRect(origin: .zero, size: size)
        for (index, sheet) in sheets.enumerated() {
            // Two skies on top of each other: when the lower one has left, the upper one is where it was.
            sheet.frame = CGRect(x: 0, y: -size.height, width: size.width, height: 2 * size.height)
            sheet.contents = picture(Self.flakes[index], size: size)
            let fall = CABasicAnimation(keyPath: "position.y")
            fall.byValue = size.height
            fall.duration = size.height / Self.speeds[index]
            fall.repeatCount = .infinity
            fall.isRemovedOnCompletion = false
            fall.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            sheet.add(fall, forKey: "fall")
        }
    }

    private func drawOpenSky() {
        let size = drawn
        guard size.width > 1, size.height > 1 else { return }
        let mask = CALayer()
        mask.frame = CGRect(origin: .zero, size: size)
        mask.contents = openSky(size: size)
        sky.mask = mask
    }

    private func picture(_ flakes: [Flake], size: CGSize) -> CGImage? {
        let scale = 2.0
        guard let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * 2 * scale), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.scaleBy(x: scale, y: scale)
        context.setLineWidth(1.4)
        context.setLineCap(.round)
        let snow = isDark ? CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1) : CGColor(srgbRed: 0x86 / 255, green: 0xB3 / 255, blue: 0xD3 / 255, alpha: 1)
        context.setFillColor(snow)
        context.setStrokeColor(snow)
        // One sky more on each side, so a flake on the seam is whole.
        for flake in flakes {
            context.setAlpha(flake.opacity)
            for sky in -1...2 {
                let x = flake.x * size.width, y = (flake.y + Double(sky)) * size.height
                guard flake.isStar else {
                    context.fillEllipse(in: CGRect(x: x - flake.radius, y: y - flake.radius, width: 2 * flake.radius, height: 2 * flake.radius))
                    continue
                }
                for arm in 0..<3 {
                    let angle = Double(arm) * .pi / 3 + 0.3, reach = flake.radius * 2.4
                    context.move(to: CGPoint(x: x - cos(angle) * reach, y: y - sin(angle) * reach))
                    context.addLine(to: CGPoint(x: x + cos(angle) * reach, y: y + sin(angle) * reach))
                }
                context.strokePath()
            }
        }
        return context.makeImage()
    }

    /// Lets the snow through, except near words: a flake fades away over 12 points before it reaches them.
    private func openSky(size: CGSize) -> CGImage? {
        let step = 3.0, wide = Int(size.width / step) + 1, high = Int(size.height / step) + 1
        var pixels = [UInt8](repeating: 0, count: wide * high * 4)
        for row in 0..<high {
            for column in 0..<wide {
                let x = Double(column) * step, y = Double(row) * step
                let distance = dry.map { hypot(max($0.minX - x, x - $0.maxX, 0), max($0.minY - y, y - $0.maxY, 0)) }.min() ?? 12
                pixels[(row * wide + column) * 4 + 3] = UInt8(min(distance / 12, 1) * 255)
            }
        }
        return CGDataProvider(data: Data(pixels) as CFData).flatMap {
            CGImage(width: wide, height: high, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: wide * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: $0, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        }
    }
}
