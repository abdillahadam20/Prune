import SwiftUI

enum Theme {
    static let ink = Color(hex: 0x2E3036)
    static let dim = Color(hex: 0x6F7177)
    static let faint = Color(hex: 0xA3A49F)
    static let line = Color(hex: 0xE7E6E1)
    static let rail = Color(hex: 0xF5F5F2)
    static let paper = Color(hex: 0xFAFAF8)
    static let selected = Color(hex: 0xE6E5E0)
    static let track = Color(hex: 0xE0E0DB)
    static let logo = Color(hex: 0x17181C)
    static let notch = Color(hex: 0xB4B6BB)
    static let brand = Color(hex: 0x267A4C)
    static let green = Color(hex: 0x2E8B57)
    static let amber = Color(hex: 0xB9770E)
    static let red = Color(hex: 0xC4432B)
    static let blue = Color(hex: 0x2F6FDE)
    static let violet = Color(hex: 0x7A5AD6)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}
