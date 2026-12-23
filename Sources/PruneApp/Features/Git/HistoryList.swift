import PruneCore
import SwiftUI

/// Reads commits and their graph off the main thread, for the full history and the short one.
enum CommitHistory {
    static func load(repo: URL, limit: Int) async -> [HistoryRow.Content]? {
        await Task.detached(priority: .userInitiated) { () -> [HistoryRow.Content]? in
            guard let commits = HistoryScanner.commits(in: repo, limit: limit) else { return nil }
            let graph = CommitGraph.rows(commits.map { ($0.hash, $0.parents) })
            return zip(commits, graph).map { HistoryRow.Content(commit: $0, graph: $1) }
        }.value
    }
}

/// All commits of one project, on every branch.
struct HistoryList: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var rows: [HistoryRow.Content] = []
    @State private var limit = Self.page
    @State private var hasMore = false
    @State private var isLoading = true
    @State private var isUnreadable = false
    @State private var shownRepo: URL?

    private static let page = 300

    private struct Request: Hashable { var repo: URL?; var limit: Int; var changes: Int }

    var body: some View {
        list
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .task(id: Request(repo: state.git.repo, limit: limit, changes: state.git.changes)) { await load() }
    }

    @ViewBuilder private var list: some View {
        if rows.isEmpty {
            Group {
                if isLoading {
                    ProgressView().controlSize(.small)
                } else {
                    Text(isUnreadable ? tr("Git cannot read this project.", "Git tidak bisa membaca proyek ini.") : tr("No commits yet.", "Belum ada commit."))
                        .foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, layout.gutter)
        } else {
            let lanes = min((rows.map(\.width).max() ?? 1), GraphCell.mostLanes)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { row in
                        HistoryRow(content: row, lanes: lanes, isSelected: row.id == state.git.commit) { state.git.commit = row.id }
                    }
                    if hasMore {
                        Button(tr("Show older commits", "Tampilkan commit yang lebih lama")) { limit += Self.page }
                            .buttonStyle(QuietButtonStyle()).disabled(isLoading).padding(.vertical, 20)
                    }
                }
                .padding(.horizontal, layout.gutter - 12)
                .padding(.bottom, 32)
            }
        }
    }

    private func load() async {
        guard let repo = state.git.repo else { return }
        if repo != shownRepo {
            rows = []
            limit = Self.page
            shownRepo = repo
        }
        isLoading = true
        let limit = limit
        // One more than needed tells whether there are older ones.
        let read = await CommitHistory.load(repo: repo, limit: limit + 1)
        // Another project may have been chosen in the meantime.
        guard !Task.isCancelled else { return }
        isUnreadable = read == nil
        hasMore = (read?.count ?? 0) > limit
        rows = Array((read ?? []).prefix(limit))
        isLoading = false
        if state.git.commit == nil { state.git.commit = rows.first?.id }
    }
}
