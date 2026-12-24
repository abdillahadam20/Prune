import PruneCore
import SwiftUI

/// The newest commits under the changed file, with a way to the whole history.
struct RecentCommits: View {
    @Environment(AppState.self) private var state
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
        .task(id: Request(repo: state.git.repo, changes: state.git.changes)) { await load() }
    }

    private var header: some View {
        HStack {
            Text("History")
                .font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
            Spacer()
            Button(tr("See all", "Lihat semua")) { state.git.tab = .history }
                .buttonStyle(RowStyle())
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.accent)
        }
        .lineLimit(1)
        .padding(.horizontal, 28)
        .padding(.top, 14)
        .padding(.bottom, 4)
    }

    private var list: some View {
        let newest = Array(rows.prefix(3))
        let lanes = min(newest.map(\.width).max() ?? 1, GraphCell.mostLanes)
        return VStack(spacing: 0) {
            ForEach(newest) { row in
                HistoryRow(content: row, lanes: lanes, time: ago(row.commit.date), here: state.git.copy?.branch, isSelected: false) {
                    // These come from every branch, so the one picked may not be on the current branch.
                    state.git.show(.all, commit: row.id)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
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
        // Enough commits behind the ones shown for the branch lines to be right.
        let read = await CommitHistory.load(repo: repo, line: nil, limit: 30)
        // Another project may have been chosen in the meantime.
        guard !Task.isCancelled, repo == state.git.repo else { return }
        rows = read?.rows ?? []
    }
}
