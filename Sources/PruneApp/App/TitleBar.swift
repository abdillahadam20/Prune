import AppKit
import SwiftUI

/// The top edge of the window. The content reaches up to it and would swallow the clicks a title bar answers.
struct TitleBar: NSViewRepresentable {
    static let height: CGFloat = 40

    func makeNSView(context: Context) -> NSView { Strip() }
    func updateNSView(_ view: NSView, context: Context) {}

    private final class Strip: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        // Dragging is started below. The system's own dragging would keep the clicks from arriving here.
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) {
            guard event.clickCount == 2 else {
                window?.performDrag(with: event)
                return
            }
            // What the user picked in System Settings, Desktop & Dock.
            switch UserDefaults.standard.string(forKey: "AppleActionOnDoubleClick") {
            case "Minimize": window?.performMiniaturize(nil)
            case "None": break
            default: window?.performZoom(nil)
            }
        }
    }
}
