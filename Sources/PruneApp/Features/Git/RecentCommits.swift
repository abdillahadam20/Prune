import PruneCore
import SwiftUI

/// The newest commits under the changes, with a way to the whole history.
struct RecentCommits: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var rows: [HistoryRow.Content] = []
    @State private var shownRepo: URL?

    private struct Request: Hashable {
        var repo: URL?
        var changes: Int
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            list
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: 190)
        .task(id: Request(repo: state.git.repo, changes: state.git.changes)) { await load() }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Text(tr("History", "Riwayat"))
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Button(tr("See all", "Lihat semua")) { state.git.tab = .history }
                    .buttonStyle(RowStyle())
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.brand)
            }
            .lineLimit(1)
            Rectangle().fill(Theme.ink.opacity(0.85)).frame(height: 1.5)
        }
        .padding(.horizontal, layout.gutter)
        .padding(.top, 6)
    }

    @ViewBuilder private var list: some View {
        let newest = Array(rows.prefix(4))
        if newest.isEmpty {
            Spacer(minLength: 0)
        } else {
            let lanes = min((rows.map(\.width).max() ?? 1), GraphCell.mostLanes)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(newest) { row in
                        HistoryRow(content: row, lanes: lanes, isSelected: row.id == state.git.commit) {
                            state.git.commit = row.id
                            state.git.tab = .history
                        }
                    }
                }
                .padding(.horizontal, layout.gutter - 12)
                .padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    private func load() async {
        guard let repo = state.git.repo else {
            rows = []
            shownRepo = nil
            return
        }
        if repo != shownRepo {
            rows = []
            shownRepo = repo
        }
        // Enough commits behind the four shown for the branch lines to be right.
        let read = await CommitHistory.load(repo: repo, limit: 30)
        // Another project may have been chosen in the meantime.
        guard !Task.isCancelled, repo == state.git.repo else { return }
        rows = read ?? []
    }
}
