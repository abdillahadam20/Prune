import SwiftUI

/// Small buttons next to a title. Drawn by hand because macOS greys its own out when the window is not in front.
struct QuietButtonStyle: ButtonStyle {
    /// For the one button on a screen that should catch the eye.
    var isTinted = false

    func makeBody(configuration: Configuration) -> some View { Chrome(configuration: configuration, isTinted: isTinted) }

    private struct Chrome: View {
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false
        let configuration: Configuration
        let isTinted: Bool

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isTinted ? Theme.accent : Theme.ink)
                .textSelection(.disabled)
                .padding(.horizontal, 12).frame(height: 32)
                .background(isTinted ? Theme.accent.opacity(isHovered ? 0.18 : 0.11) : isHovered ? Theme.rail : Theme.surface,
                            in: RoundedRectangle(cornerRadius: 8))
                .overlay { if !isTinted { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) } }
                .contentShape(Rectangle())
                .opacity(!isEnabled ? 0.45 : configuration.isPressed ? 0.6 : 1)
                .onHover { isHovered = $0 && isEnabled }
                .pointingHand(isEnabled)
        }
    }
}
