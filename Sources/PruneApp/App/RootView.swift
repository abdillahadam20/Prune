import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        GeometryReader { window in
            let layout = Layout(width: window.size.width)
            Group {
                if state.hasStarted { main(layout) } else { OnboardingView() }
            }
            .environment(\.layout, layout)
            .textSelection(.enabled)
            // Texts are plain strings, so a new language needs new views. The tasks below keep running.
            .id(state.language)
        }
        .background(.white)
        .overlay(alignment: .top) { TitleBar().frame(height: TitleBar.height) }
        .ignoresSafeArea()
        .preferredColorScheme(.light)
        .task(id: state.hasStarted) { await state.scanOnLaunch() }
        .task { await state.watchUsage() }
        // Not before the welcome screen is answered.
        .task(id: state.hasStarted) { if state.hasStarted { await state.updates.watch() } }
        .task { await state.watchApps() }
    }

    private func main(_ layout: Layout) -> some View {
        HStack(spacing: 0) {
            Sidebar().frame(width: Layout.sidebar)
            Rectangle().fill(Theme.line).frame(width: 1)
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            // Git has its own buttons and needs the room.
            if state.section != .git {
                Rectangle().fill(Theme.line).frame(width: 1)
                PlanPanel().frame(width: layout.plan)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch state.section {
        case .overview: OverviewView()
        case .work: WorkView()
        case .git: GitView()
        case .clean: CleanView()
        case .optimize: OptimizeView()
        case .uninstall: UninstallView()
        case .diskMap: DiskMapView()
        }
    }
}
