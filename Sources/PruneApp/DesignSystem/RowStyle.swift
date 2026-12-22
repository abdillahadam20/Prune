import SwiftUI

/// For rows and text links: no button chrome, a light press effect, and text that lets clicks through
/// (selectable text would swallow them).
struct RowStyle: ButtonStyle {
    /// Keeps a row that cannot be ticked fully readable.
    var fadesWhenDisabled = true

    func makeBody(configuration: Configuration) -> some View { Row(configuration: configuration, fades: fadesWhenDisabled) }

    private struct Row: View {
        @Environment(\.isEnabled) private var isEnabled
        let configuration: Configuration
        let fades: Bool

        var body: some View {
            configuration.label
                .textSelection(.disabled)
                .opacity(!isEnabled && fades ? 0.5 : configuration.isPressed ? 0.6 : 1)
                .pointingHand(isEnabled)
        }
    }
}

extension View {
    /// The hand cursor. macOS keeps the arrow over buttons, but Prune's rows do not look like buttons.
    @ViewBuilder func pointingHand(_ active: Bool = true) -> some View {
        if #available(macOS 15, *) {
            pointerStyle(active ? .link : nil)
        } else {
            onContinuousHover { phase in
                if active, case .active = phase { NSCursor.pointingHand.set() } else { NSCursor.arrow.set() }
            }
        }
    }
}
