import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        GeometryReader { window in
            let layout = Layout(width: window.size.width)
            Group {
                if state.hasStarted { main() } else { OnboardingView() }
            }
            .environment(\.layout, layout)
            .textSelection(.enabled)
            // Texts are plain strings and colours are asked for once, so a new language or look needs new views. The tasks below keep running.
            .id("\(state.language) \(state.isGlass)")
        }
        .background { WindowBackground(isGlass: state.isGlass) }
        .overlay(alignment: .top) {
            if !state.hasStarted { TitleBar().frame(height: TitleBar.height) }
        }
        .ignoresSafeArea()
        .task(id: state.hasStarted) { await state.scanOnLaunch() }
        .task { await state.watchUsage() }
        // Not before the welcome screen is answered.
        .task { state.updates.greet(isNewUser: !state.hasStarted) }
        .task(id: state.hasStarted) { if state.hasStarted { await state.updates.watch(state) } }
        .task { await state.watchApps() }
        .task { await state.watchVolumes() }
    }

    private var showsPlan: Bool {
        // Git has its own buttons and needs the room.
        if state.section == .git { return false }
        if state.section == .overview { return state.isRunningPlan || state.planResults != nil }
        return true
    }

    private func main() -> some View {
        VStack(spacing: 0) {
            TopBar()
            content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            if showsPlan { PlanBar().tourStop(.plan) }
        }
        .overlay(alignment: .bottomTrailing) { if state.offersGlass { GlassOffer().transition(.opacity) } }
        .showsTour()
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
