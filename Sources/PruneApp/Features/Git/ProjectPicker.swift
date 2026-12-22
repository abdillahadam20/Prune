import PruneCore
import SwiftUI

/// The searchable list of projects that the name on the Git screen opens.
struct ProjectPicker: View {
    @Environment(AppState.self) private var state
    @State private var query = ""
    let onPick: (URL) -> Void

    var body: some View {
        let groups = groups()
        PickerPanel(prompt: tr("Search projects", "Cari proyek"), query: $query, onSubmit: { pick(groups) }) {
            if groups.isEmpty {
                Text(tr("No project matches.", "Tidak ada proyek yang cocok."))
                    .font(.system(size: 13)).foregroundStyle(Theme.dim).padding(10)
            } else {
                ForEach(groups) { group in
                    PickerHeader(title: group.title)
                    ForEach(group.rows) { row in
                        PickerRow(symbol: "folder", title: row.title, subtitle: row.subtitle, note: row.note,
                                  isCurrent: row.repo == state.git.repo) { onPick(row.repo) }
                    }
                }
            }
        }
    }

    private struct Row: Identifiable {
        let repo: URL
        let title: String
        let subtitle: String
        let note: String?
        var id: URL { repo }
    }

    private struct Group: Identifiable {
        let title: String
        let rows: [Row]
        var id: String { title }
    }

    /// Worked on lately first, then the rest, then what tools put here. Left out when empty.
    private func groups() -> [Group] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let items = Dictionary(grouping: state.work?.items ?? [], by: \.repo)
        let cutoff = Date().addingTimeInterval(-WorkItem.staleAfter)
        var lately: [Row] = [], other: [Row] = [], tools: [Row] = []
        for repo in state.gitRepos {
            let newest = (items[repo] ?? []).compactMap(\.lastCommit).max()
            guard matches(repo) else { continue }
            let row = Row(repo: repo, title: repo.lastPathComponent,
                          subtitle: self.subtitle(of: repo, items: items[repo] ?? []),
                          note: newest.map { ago($0) })
            if ProjectSearch.isFromTool(repo, home: home) {
                tools.append(row)
            } else if let newest, newest >= cutoff {
                lately.append(row)
            } else {
                other.append(row)
            }
        }
        return [Group(title: tr("Worked on lately", "Baru dikerjakan"), rows: lately),
                Group(title: tr("Other projects", "Proyek lain"), rows: other),
                Group(title: tr("Installed by tools", "Dipasang oleh alat"), rows: tools)].filter { !$0.rows.isEmpty }
    }

    private func matches(_ repo: URL) -> Bool {
        ProjectSearch.matches(repo.lastPathComponent + " " + (repo.path as NSString).abbreviatingWithTildeInPath, query: query)
    }

    private func subtitle(of repo: URL, items: [WorkItem]) -> String {
        let parent = (repo.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        let open = items.filter { !$0.worktree.isMain && $0.state != .missing }.count
        guard open > 0 else { return parent }
        return counted(open, "open task", "pekerjaan terbuka") + ", " + parent
    }

    /// Return takes the first project on screen.
    private func pick(_ groups: [Group]) {
        guard let first = groups.first?.rows.first else { return }
        onPick(first.repo)
    }
}
