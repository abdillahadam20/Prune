import Observation
import PruneCore

enum Section: String, CaseIterable, Identifiable {
    case overview, work, clean, optimize, uninstall, diskMap
    var id: Self { self }

    var title: String {
        switch self {
        case .overview: "Ringkasan"
        case .work: "Pekerjaan"
        case .clean: "Bersihkan"
        case .optimize: "Optimalkan"
        case .uninstall: "Uninstall"
        case .diskMap: "Jelajah disk"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "house"
        case .work: "arrow.triangle.branch"
        case .clean: "sparkles"
        case .optimize: "bolt"
        case .uninstall: "trash"
        case .diskMap: "square.split.2x2"
        }
    }
}

@MainActor
@Observable
final class AppState {
    var section: Section = .overview
}
