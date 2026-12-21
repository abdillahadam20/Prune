import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var state = state
        NavigationSplitView {
            List(Section.allCases, selection: $state.section) { section in
                Label(section.title, systemImage: section.symbol).tag(section)
            }
            .navigationSplitViewColumnWidth(232)
        } detail: {
            HStack(spacing: 0) {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                Divider()
                PlanPanel()
                    .frame(width: 360)
            }
        }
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
