import os
import SwiftUI

/// Cards like glass, on top of light or dark. `Theme` asks it for every colour that lets something through.
enum Glass {
    static let key = "glass"
    private static let stored = OSAllocatedUnfairLock(initialState: UserDefaults.standard.bool(forKey: key))
    static var isOn: Bool {
        get { stored.withLock { $0 } }
        set { stored.withLock { $0 = newValue } }
    }
}

/// What the window lies on: plain, or with a few soft colours for the glass cards to lie over.
struct WindowBackground: View {
    /// Passed in, because SwiftUI does not draw a view again when nothing it was given has changed.
    let isGlass: Bool

    /// Drawn for a window of 1440 by 900; the places are parts of the window. The colours have no edge, so a card
    /// over them looks frosted without a blur.
    private static let tints: [(x: Double, y: Double, color: Color)] = [
        (0.15, 0.47, Color(light: 0x4FC79A, dark: 0x2C7D5E)),
        (0.50, 0.66, Color(light: 0x5B9DF5, dark: 0x2F5C9E)),
        (0.87, 0.41, Color(light: 0xA98BF2, dark: 0x5F4A9C)),
        (0.81, 0.94, Color(light: 0xFF9D7A, dark: 0x96543C)),
        (0.12, 0.94, Color(light: 0x4AA8E8, dark: 0x28628C)),
    ]

    var body: some View {
        Theme.solid.overlay {
            if isGlass {
                GeometryReader { window in
                    let radius = 0.4 * max(window.size.width, window.size.height)
                    ForEach(Self.tints.indices, id: \.self) { index in
                        let tint = Self.tints[index]
                        RadialGradient(stops: [.init(color: tint.color.opacity(0.42), location: 0), .init(color: tint.color.opacity(0.2), location: 0.5),
                                               .init(color: tint.color.opacity(0), location: 1)],
                                       center: UnitPoint(x: tint.x, y: tint.y), startRadius: 0, endRadius: radius)
                    }
                }
            }
        }
    }
}

extension View {
    /// The light along the edge of a pane of glass, and its shadow.
    @ViewBuilder func glassEdge(radius: CGFloat) -> some View {
        if Glass.isOn {
            background {
                // Only around the card: inside, it would show through the glass.
                RoundedRectangle(cornerRadius: radius).fill(.black).shadow(color: .black.opacity(0.16), radius: 12, y: 8)
                    .mask { Rectangle().padding(-40).overlay { RoundedRectangle(cornerRadius: radius).blendMode(.destinationOut) }.compositingGroup() }
                    .allowsHitTesting(false)
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius)
                    .strokeBorder(LinearGradient(colors: [Theme.shine, Theme.shine.opacity(0.25), Theme.shine.opacity(0.6)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                    .allowsHitTesting(false)
            }
        } else {
            self
        }
    }
}
