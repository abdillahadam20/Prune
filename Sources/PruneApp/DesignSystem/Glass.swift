import AppKit
import os
import SwiftUI

/// A see-through window, on top of light or dark. `Theme` asks it for every colour that lets something through.
enum Glass {
    static let key = "glass"
    private static let stored = OSAllocatedUnfairLock(initialState: UserDefaults.standard.bool(forKey: key))
    static var isOn: Bool {
        get { stored.withLock { $0 } }
        set { stored.withLock { $0 = newValue } }
    }
}

/// What the window lies on: plain, or the blurred desktop with a veil so words stay easy to read.
struct WindowBackground: View {
    /// Passed in, because SwiftUI does not draw a view again when nothing it was given has changed.
    let isGlass: Bool

    var body: some View {
        if isGlass { DesktopBlur().overlay(Theme.veil) } else { Theme.solid }
    }
}

/// macOS itself makes this opaque when the user asked for less transparency.
private struct DesktopBlur: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .sidebar
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}

extension View {
    /// The light along the edge of a pane of glass.
    @ViewBuilder func glassEdge(radius: CGFloat) -> some View {
        if Glass.isOn {
            overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(LinearGradient(colors: [Theme.shine, Theme.shine.opacity(0.25), Theme.shine.opacity(0.6)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        } else {
            self
        }
    }
}
