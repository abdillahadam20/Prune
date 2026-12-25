import AppKit
import SwiftUI

enum Theme {
    static let ink = Color(light: 0x2E3036, dark: 0xECECE8)
    static let dim = Color(light: 0x6F7177, dark: 0xA3A5AB)
    static let faint = Color(light: 0xA3A49F, dark: 0x74767C)
    static let line = Color(light: 0xE7E6E1, dark: 0x34363B)
    /// The window, dialogs, and boxes that lie on a tinted card.
    static let surface = Color(light: 0xFFFFFF, dark: 0x1B1C1F)
    static let rail = Color(light: 0xF5F5F2, dark: 0x25272B)
    static let paper = Color(light: 0xFAFAF8, dark: 0x212326)
    static let selected = Color(light: 0xE6E5E0, dark: 0x36383E)
    /// The chosen half of a switch, which lies on `selected`.
    static let raised = Color(light: 0xFFFFFF, dark: 0x53565E)
    static let track = Color(light: 0xE0E0DB, dark: 0x3D3F45)
    static let logo = Color(light: 0x17181C, dark: 0xECECE8)
    /// Black in both, so the menu looks like the notch of a Mac. A dark window needs the edge to tell it apart.
    static let notch = Color(light: 0x17181C, dark: 0x0B0C0E)
    static let notchEdge = Color(hex: 0x3F4147)
    static let notchGreen = Color(hex: 0x2E8B57)
    static let notchIcon = Color(hex: 0xB4B6BB)
    /// Under white text, so it is the same in both. As a text or an icon it is `accent`.
    static let brand = Color(hex: 0x267A4C)
    static let danger = Color(hex: 0xC4432B)
    static let accent = Color(light: 0x267A4C, dark: 0x62C48C)
    static let green = Color(light: 0x2E8B57, dark: 0x4FB57E)
    static let amber = Color(light: 0xB9770E, dark: 0xDFA144)
    static let red = Color(light: 0xC4432B, dark: 0xEE7A62)
    static let blue = Color(light: 0x2F6FDE, dark: 0x6FA0F5)
    static let teal = Color(light: 0x17808C, dark: 0x4FB9C6)
    static let brown = Color(light: 0x96573A, dark: 0xCF9474)
    static let violet = Color(light: 0x7A5AD6, dark: 0xA68CF0)
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }

    /// Picks itself again whenever the window turns light or dark.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            NSColor(hex: appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light)
        })
    }
}

private extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, alpha: 1)
    }
}
