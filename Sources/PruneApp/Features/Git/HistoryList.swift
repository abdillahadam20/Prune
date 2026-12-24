import PruneCore
import SwiftUI

/// What the history shows, read and put in order off the main thread.
struct CommitHistory: Sendable {
    enum Entry: Identifiable, Sendable {
        /// A new day, with the branch lines that run past its heading.
        case day(Date, through: [Int])
        case commit(HistoryRow.Content)

        var id: String {
            switch self {
            case .day(let date, _): "day \(date.timeIntervalSince1970)"
            case .commit(let content): content.id
            }
        }
    }

    var rows: [HistoryRow.Content] = []
    var entries: [Entry] = []
    /// The commit of the main branch this one started from.
    var start: HistoryRow.Content?
    var hasMore = false

    /// One branch, or everything without one. Nil when git cannot read the project.
    static func load(repo: URL, line: BranchLine?, limit: Int) async -> CommitHistory? {
        await Task.detached(priority: .userInitiated) { () -> CommitHistory? in
            // One more than needed tells whether there are older ones.
            var history: CommitHistory
            if let line {
                guard let read = HistoryScanner.commits(of: line, in: repo, limit: limit + 1) else { return nil }
                history = branch(read.own, start: read.start, limit: limit)
            } else {
                guard let commits = HistoryScanner.commits(in: repo, limit: limit + 1) else { return nil }
                let graph = CommitGraph.rows(commits.map { ($0.hash, $0.parents) })
                history = CommitHistory(rows: zip(commits, graph).prefix(limit).map { HistoryRow.Content(commit: $0, graph: $1) }, hasMore: commits.count > limit)
            }
            let unpushed = HistoryScanner.unpushed(in: repo)
            for index in history.rows.indices { history.rows[index].isUnpushed = unpushed.contains(history.rows[index].id) }
            history.entries = line == nil ? byDay(history.rows) : history.rows.map(Entry.commit)
            return history
        }.value
    }

    private static func branch(_ commits: [Commit], start: Commit?, limit: Int) -> CommitHistory {
        let hasMore = commits.count > limit
        let start = hasMore ? nil : start
        let own = commits.prefix(limit)
        let known = Set(own.map(\.hash))
        var links = own.map { commit -> (hash: String, parents: [String]) in
            // Without a start this is the main line, where every commit follows from the one below it.
            guard let start else { return (commit.hash, Array(commit.parents.prefix(1))) }
            let inside = commit.parents.filter(known.contains)
            // Lines into main all end at the one commit of it that is shown.
            return (commit.hash, inside.isEmpty ? [start.hash] : inside)
        }
        if let start { links.append((start.hash, [])) }
        let graph = CommitGraph.rows(links)
        return CommitHistory(rows: zip(own, graph).map { HistoryRow.Content(commit: $0, graph: $1) },
                             start: start.map { HistoryRow.Content(commit: $0, graph: graph[graph.count - 1]) }, hasMore: hasMore)
    }

    private static func byDay(_ rows: [HistoryRow.Content]) -> [Entry] {
        var entries: [Entry] = []
        var day: Date?
        for (index, row) in rows.enumerated() {
            let own = Calendar.current.startOfDay(for: row.commit.date)
            // Branches can put an older commit first. A day never gets a second heading.
            if day.map({ own < $0 }) ?? true {
                let above = index > 0 ? rows[index - 1].graph : nil
                entries.append(.day(own, through: above.map { Array(Set($0.passing + $0.outgoing)) } ?? []))
                day = own
            }
            entries.append(.commit(row))
        }
        return entries
    }
}

/// Branches at the left, the commits of the chosen one, and what the clicked commit changed.
struct HistoryView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var lines: [BranchLine]?
    @State private var linesRepo: URL?

    private var git: GitState { state.git }

    private struct Request: Hashable { var repo: URL?; var changes: Int; var branches: [Branch] }

    var body: some View {
        HStack(alignment: .top, spacing: layout.isCompact ? 18 : 26) {
            if let lines, linesRepo == git.repo, git.copy != nil || git.isUnreadable {
                let chosen = chosen(lines)
                if !lines.isEmpty { BranchLines(lines: lines, chosen: chosen).frame(width: layout.isCompact ? 200 : 268) }
                CommitList(line: chosen, tint: chosen.map(state.color))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ProgressView().controlSize(.small).padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            detail
        }
        .padding(.horizontal, layout.gutter)
        .task(id: Request(repo: git.repo, changes: git.changes, branches: git.branches)) {
            guard let repo = git.repo else { return }
            let read = await Task.detached(priority: .userInitiated) { HistoryScanner.lines(in: repo) }.value
            guard !Task.isCancelled else { return }
            lines = read ?? []
            linesRepo = repo
        }
    }

    private func chosen(_ lines: [BranchLine]) -> BranchLine? {
        switch git.scope {
        case .all: nil
        case .current: lines.first { $0.id == git.copy?.branch }
        case .branch(let name): lines.first { $0.id == name }
        }
    }

    private var detail: some View {
        Group {
            if let repo = git.repo, let commit = git.commit {
                CommitDetailView(repo: repo, hash: commit, lines: lines ?? []).id(commit)
            } else {
                Text(tr("Click a commit to see what changed.", "Klik satu commit untuk melihat apa yang berubah."))
                    .font(.system(size: 14)).foregroundStyle(Theme.dim)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(width: layout.isCompact ? 360 : 490)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 16))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(.bottom, 24)
    }
}

/// The commits of one branch, or of all of them by day.
private struct CommitList: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    /// Nil for all branches.
    let line: BranchLine?
    let tint: Color?
    @State private var history = CommitHistory()
    @State private var limit = Self.page
    @State private var isLoading = true
    @State private var isUnreadable = false
    @State private var shown: Source?

    private static let page = 300
    /// More rows than this scroll, and the push box then stays in sight below them.
    private static let fitting = 6

    private struct Source: Hashable { var repo: URL?; var name: String? }
    private struct Request: Hashable { var repo: URL?; var line: BranchLine?; var limit: Int; var changes: Int }

    private var git: GitState { state.git }

    var body: some View {
        list.task(id: Request(repo: git.repo, line: line, limit: limit, changes: git.changes)) { await load() }
    }

    @ViewBuilder private var list: some View {
        if shown != Source(repo: git.repo, name: line?.id) {
            ProgressView().controlSize(.small).padding(12)
        } else if history.rows.isEmpty {
            Text(isUnreadable ? tr("Git cannot read this project.", "Git tidak bisa membaca proyek ini.") : tr("No commits yet.", "Belum ada commit."))
                .foregroundStyle(Theme.dim).padding(12)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                if let line { header(line) }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        rows
                        if history.rows.count <= Self.fitting { pushBox.padding(.top, 16) }
                    }
                    .padding(.bottom, 32)
                }
                // Another branch starts at its top again.
                .id(shown)
                if history.rows.count > Self.fitting { pushBox.padding(.top, 8).padding(.bottom, 24) }
            }
        }
    }

    private func header(_ line: BranchLine) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(line.id).font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink).truncationMode(.middle)
            Text(remark(line)).font(.system(size: 13)).foregroundStyle(Theme.dim)
        }
        .lineLimit(1)
        .padding(.horizontal, 12).padding(.bottom, 8)
        .help(line.id)
    }

    private func remark(_ line: BranchLine) -> String {
        if line.isMain { return tr("The version everything ends up in", "Versi tempat semua pekerjaan digabung") }
        let main = git.copy?.mainBranch ?? "main"
        if line.ahead == 0 { return tr("Everything here is in \(main) too", "Semua isinya sudah ada di \(main)") }
        return counted(line.ahead, "commit", "commit") + tr(" that \(main) does not have", " yang belum ada di \(main)")
    }

    @ViewBuilder private var rows: some View {
        let lanes = min(((history.rows + [history.start].compactMap { $0 }).map(\.width).max() ?? 1), layout.isCompact ? 5 : GraphCell.mostLanes)
        ForEach(history.entries) { entry in
            switch entry {
            case .day(let date, let through): day(date, through, lanes)
            case .commit(let row):
                HistoryRow(content: row, lanes: lanes, time: time(row), here: git.copy?.branch, tint: tint,
                           isSelected: row.id == git.commit) { git.commit = row.id }
            }
        }
        if let start = history.start { startRow(start, lanes) }
        if history.hasMore {
            Button(tr("Show older commits", "Tampilkan commit yang lebih lama")) { limit += Self.page }
                .buttonStyle(QuietButtonStyle()).disabled(isLoading)
                .frame(maxWidth: .infinity).padding(.vertical, 20)
        }
    }

    private func time(_ row: HistoryRow.Content) -> String {
        guard line != nil else { return row.commit.date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Language.current.locale)) }
        return ago(row.commit.date) + (row.commit.fileCount.map { ", " + counted($0, "file", "file") } ?? "")
    }

    private func day(_ date: Date, _ through: [Int], _ lanes: Int) -> some View {
        HStack(spacing: 10) {
            GraphGap(through: through, lanes: lanes)
            Text(dayName(date)).font(.system(size: 13, weight: .bold)).foregroundStyle(Theme.ink).lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(height: 36, alignment: .leading)
    }

    private func dayName(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return tr("Today", "Hari ini") }
        if Calendar.current.isDateInYesterday(date) { return tr("Yesterday", "Kemarin") }
        let isThisYear = Calendar.current.isDate(date, equalTo: Date(), toGranularity: .year)
        let style = Date.FormatStyle(locale: Language.current.locale).day().month(.wide)
        return date.formatted(isThisYear ? style.weekday(.wide) : style.year())
    }

    private func startRow(_ start: HistoryRow.Content, _ lanes: Int) -> some View {
        let main = git.copy?.mainBranch ?? "main"
        return Button { git.commit = start.id } label: {
            HStack(spacing: 10) {
                GraphCell(row: start.graph, lanes: lanes, height: 60, tint: Theme.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Continues from \(main)", "Lanjutan dari \(main)")).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.accent)
                    Text(start.commit.subject + ", " + ago(start.commit.date)).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12).frame(height: 60)
            .background(start.id == git.commit ? Theme.selected.opacity(0.75) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(start.commit.subject)
    }

    /// Only the branch the folder is on can be pushed from here.
    @ViewBuilder private var pushBox: some View {
        if let line, let copy = git.copy, line.id == copy.branch, copy.remote != nil, copy.ahead > 0 {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(counted(copy.ahead, "commit", "commit") + tr(" not pushed", " belum di-push")).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(tr("An open circle is only on this Mac.", "Lingkaran kosong baru ada di Mac ini."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button { git.isConfirmingPush = true } label: {
                    Text("Push").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 18).frame(height: 38)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 10))
                        .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle()).disabled(git.running != nil)
            }
            .padding(14)
            .background(Theme.amber.opacity(0.13), in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func load() async {
        guard let repo = git.repo else { return }
        let source = Source(repo: repo, name: line?.id)
        if source != shown, limit != Self.page {
            // Starts this again with the shorter list.
            limit = Self.page
            return
        }
        isLoading = true
        let read = await CommitHistory.load(repo: repo, line: line, limit: limit)
        // Another branch or project may have been chosen in the meantime.
        guard !Task.isCancelled else { return }
        isUnreadable = read == nil
        history = read ?? CommitHistory()
        shown = source
        isLoading = false
        if git.commit == nil { git.commit = history.rows.first?.id }
    }
}
