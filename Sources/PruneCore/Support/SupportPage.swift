import Foundation

/// Where people can give something for Prune.
public enum SupportPage: String, CaseIterable, Sendable {
    case github = "GitHub Sponsors", saweria = "Saweria"

    public var url: URL {
        switch self {
        case .github: URL(string: "https://github.com/sponsors/abdillahadam20")!
        case .saweria: URL(string: "https://saweria.co/adamabdillah20")!
        }
    }
}
