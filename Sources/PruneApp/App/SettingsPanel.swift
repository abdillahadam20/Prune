import PruneCore
import SwiftUI

/// Behind the gear at the top right.
struct SettingsPanel: View {
    @Environment(AppState.self) private var state
    let onNews: () -> Void
    let onTour: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            UpdateRow()
            Toggle(tr("Check for Updates Every Day", "Cek Pembaruan Tiap Hari"), isOn: Bindable(state.updates).checksDaily)
                .font(.system(size: 13))
            line("sparkles", tr("What's new", "Yang baru"), action: onNews)
            line("signpost.right", tr("Take the tour", "Lihat tur singkat"), action: onTour).disabled(state.isRunningPlan)
            AppearanceSwitch()
            LanguageSwitch()
        }
        .padding(18)
        .frame(width: 280)
        .background(Theme.surface)
    }

    private func line(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 12, weight: .medium)).frame(width: 14)
                Text(title)
                Spacer(minLength: 0)
            }
            .font(.system(size: 12.5)).foregroundStyle(Theme.ink).frame(height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}
