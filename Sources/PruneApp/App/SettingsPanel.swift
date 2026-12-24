import PruneCore
import SwiftUI

/// Behind the gear at the top right.
struct SettingsPanel: View {
    @Environment(AppState.self) private var state

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            UpdateRow()
            Toggle(tr("Check for Updates Every Day", "Cek Pembaruan Tiap Hari"), isOn: Bindable(state.updates).checksDaily)
                .font(.system(size: 13))
            AppearanceSwitch()
            LanguageSwitch()
        }
        .padding(18)
        .frame(width: 280)
        .background(Theme.surface)
    }
}
