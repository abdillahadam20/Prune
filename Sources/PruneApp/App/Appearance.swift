import AppKit
import PruneCore

/// Light unless the user asks for something else.
enum Appearance: String, CaseIterable {
    case light, dark, system

    var name: String {
        switch self {
        case .light: tr("Light", "Terang")
        case .dark: tr("Dark", "Gelap")
        case .system: tr("Like macOS", "Ikut macOS")
        }
    }

    static var saved: Appearance {
        UserDefaults.standard.string(forKey: "appearance").flatMap(Appearance.init) ?? .light
    }

    /// Set on the whole app, so dialogs, popovers and menus follow without asking each one.
    @MainActor func apply() {
        NSApplication.shared.appearance = switch self {
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        case .system: nil
        }
    }
}
