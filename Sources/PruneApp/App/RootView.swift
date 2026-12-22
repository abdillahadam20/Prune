import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        GeometryReader { window in
            let layout = Layout(width: window.size.width)
            HStack(spacing: 0) {
                Sidebar().frame(width: Layout.sidebar)
                Rectangle().fill(Theme.line).frame(width: 1)
                content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Rectangle().fill(Theme.line).frame(width: 1)
                PlanPanel().frame(width: layout.plan)
            }
            .environment(\.layout, layout)
            .textSelection(.enabled)
            // Texts are plain strings, so a new language needs new views. The tasks below keep running.
            .id(state.language)
        }
        .background(.white)
        .ignoresSafeArea()
        .preferredColorScheme(.light)
        .task { await state.scanWork() }
        .task { await state.watchUsage() }
        .task { await state.watchApps() }
    }

    @ViewBuilder private var content: some View {
        switch state.section {
        case .overview: OverviewView()
        case .work: WorkView()
        case .clean: CleanView()
        case .optimize: OptimizeView()
        case .uninstall: UninstallView()
        case .diskMap: DiskMapView()
        }
    }
}
