import AppKit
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
            Toggle(tr("Install Small Fixes by Itself", "Pasang Perbaikan Kecil Otomatis"), isOn: Bindable(state.updates).installsFixes)
                .font(.system(size: 13)).disabled(!state.updates.checksDaily)
                .help(tr("Only while you are in another app. Bigger versions always ask first.", "Hanya saat kamu sedang di app lain. Versi yang lebih besar selalu bertanya dulu."))
            line("sparkles", tr("What's new", "Yang baru"), action: onNews)
            line("signpost.right", tr("Take the tour", "Lihat tur singkat"), action: onTour).disabled(state.isRunningPlan)
            Menu {
                ForEach(SupportPage.allCases, id: \.self) { page in Button(page.rawValue) { NSWorkspace.shared.open(page.url) } }
            } label: {
                Label(tr("Support Prune", "Dukung Prune"), systemImage: "heart").font(.system(size: 12.5)).foregroundStyle(Theme.ink)
            }
            .menuStyle(.borderlessButton).fixedSize()
            AppearanceSwitch()
            Toggle(tr("Glass Look", "Efek Kaca"), isOn: Binding(get: { state.isGlass }, set: { state.chooseGlass($0) })).font(.system(size: 13))
            Toggle(tr("Holiday Decorations", "Hiasan Musiman"), isOn: Bindable(state).dressesUp).font(.system(size: 13))
                .help(tr("Lights and snow around Christmas and New Year.", "Lampu dan salju di sekitar Natal dan Tahun Baru."))
            LanguageSwitch()
        }
        .padding(18)
        .frame(width: 280)
        .background(Theme.solid)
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
