import SwiftUI

@main
struct PruneApp: App {
    @State private var state = AppState()

    var body: some Scene {
        WindowGroup("Prune") {
            RootView()
                .environment(state)
                .frame(minWidth: 1100, minHeight: 720)
        }
    }
}
