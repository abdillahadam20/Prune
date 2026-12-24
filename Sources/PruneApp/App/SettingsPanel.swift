import PruneCore
import SwiftUI

/// Behind the gear at the top right.
struct SettingsPanel: View {
    @Environment(AppState.self) private var state
    let onNews: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            UpdateRow()
            Toggle(tr("Check for Updates Every Day", "Cek Pembaruan Tiap Hari"), isOn: Bindable(state.updates).checksDaily)
                .font(.system(size: 13))
            Button(action: onNews) {
                HStack(spacing: 7) {
                    Image(systemName: "sparkles").font(.system(size: 12, weight: .medium)).frame(width: 14)
                    Text(tr("What's new", "Yang baru"))
                    Spacer(minLength: 0)
                }
                .font(.system(size: 12.5)).foregroundStyle(Theme.ink).frame(height: 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            AppearanceSwitch()
            LanguageSwitch()
        }
        .padding(18)
        .frame(width: 280)
        .background(Theme.surface)
    }
}
