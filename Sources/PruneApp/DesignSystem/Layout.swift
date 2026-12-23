import SwiftUI

/// Spacing that follows the window width. The design is drawn at 1440; the window goes down to 1100.
struct Layout: Equatable, Sendable {
    let isCompact: Bool

    init(width: CGFloat = 1440) { isCompact = width < 1320 }

    var gutter: CGFloat { isCompact ? 32 : 48 }
    var titleSize: CGFloat { isCompact ? 26 : 30 }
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
