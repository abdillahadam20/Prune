import PruneCore
import SwiftUI

struct LanguageSwitch: View {
    @Environment(AppState.self) private var state

    var body: some View {
        SegmentSwitch(label: tr("Language", "Bahasa"), options: [(value: Language.english, name: "English"), (value: .indonesian, name: "Indonesia")],
                      selection: state.language) { state.language = $0 }
    }
}

struct AppearanceSwitch: View {
    @Environment(AppState.self) private var state

    var body: some View {
        SegmentSwitch(label: tr("Appearance", "Tampilan"), options: Appearance.allCases.map { (value: $0, name: $0.name) },
                      selection: state.appearance) { state.appearance = $0 }
    }
}
