import SwiftUI

/// Spacing that follows the window width. The design is drawn at 1440; the window goes down to 1100.
struct Layout: Equatable, Sendable {
    let isCompact: Bool

    init(width: CGFloat = 1440) { isCompact = width < 1320 }

    static let sidebar: CGFloat = 232
    var plan: CGFloat { isCompact ? 300 : 360 }
    var planPadding: CGFloat { isCompact ? 24 : 32 }
    var gutter: CGFloat { isCompact ? 32 : 56 }
    var titleSize: CGFloat { isCompact ? 26 : 32 }
    var reason: CGFloat { isCompact ? 212 : 260 }
}

// Written out because the @Entry macro needs full Xcode, not just the Command Line Tools.
private struct LayoutKey: EnvironmentKey {
    static let defaultValue = Layout()
}

extension EnvironmentValues {
    var layout: Layout {
        get { self[LayoutKey.self] }
        set { self[LayoutKey.self] = newValue }
    }
}
