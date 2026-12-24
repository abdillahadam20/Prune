import AppKit
import PruneCore
import SwiftUI

@main
struct PruneApp: App {
    @State private var state = AppState()

    init() {
        // Under `swift run` there is no app bundle, and macOS then denies full screen and the Dock icon.
        NSApplication.shared.setActivationPolicy(.regular)
        if Bundle.main.bundleIdentifier == nil, let icon = NSImage(contentsOfFile: "packaging/Prune.icns") {
            NSApplication.shared.applicationIconImage = icon
        }
        // The design is light only, so menus and dialogs must not follow a dark system theme either.
        NSApplication.shared.appearance = NSAppearance(named: .aqua)
    }

    var body: some Scene {
        WindowGroup("Prune") {
            RootView()
                .environment(state)
                .frame(minWidth: 1100, minHeight: 720)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(tr("Check for Updates…", "Cek Pembaruan…")) { Task { await state.updates.check() } }
                    .disabled(state.updates.version == nil || state.updates.isBusy || !state.hasStarted)
                Toggle(tr("Check for Updates Every Day", "Cek Pembaruan Tiap Hari"), isOn: Bindable(state.updates).checksDaily)
            }
            CommandGroup(replacing: .help) {
                Button(tr("Send Feedback…", "Kirim Masukan…")) { state.isGivingFeedback = true }
                    .disabled(!state.hasStarted)
            }
        }
    }
}
