import AppKit
import PruneCore
import SwiftUI

/// Changes and commits of one project folder. The clicked file or commit is shown at the right.
struct GitView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    private var git: GitState { state.git }

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    ProjectMenu()
                    SyncBar()
                    if let notice = git.notice { NoticeView(notice: notice) }
                    tabs
                }
                .padding(.horizontal, layout.gutter)
                .padding(.top, 58)
                .padding(.bottom, 14)
                if git.tab == .changes { ChangesList() } else { HistoryList() }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            Rectangle().fill(Theme.line).frame(width: 1)
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .frame(width: layout.isCompact ? 390 : 560)
                .background(Theme.paper)
        }
        // Edits made elsewhere show up by themselves.
        .task(id: git.folder) {
            while !Task.isCancelled {
                await git.refresh()
                try? await Task.sleep(for: .seconds(4))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in Task { await git.refresh() } }
    }

    private var tabs: some View {
        HStack(spacing: 2) {
            tab(.changes, tr("Changes", "Perubahan") + (git.copy.map { $0.files.isEmpty ? "" : " (\($0.files.count))" } ?? ""))
            tab(.history, tr("History", "Riwayat"))
        }
        .padding(3)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 9))
    }

    private func tab(_ tab: GitState.Tab, _ title: String) -> some View {
        let selected = git.tab == tab
        return Button { git.tab = tab } label: {
            Text(title).font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.ink : Theme.dim)
                .frame(maxWidth: .infinity).frame(height: 28)
                .background {
                    if selected { RoundedRectangle(cornerRadius: 6.5).fill(.white).shadow(color: .black.opacity(0.1), radius: 1.5, y: 1) }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var detail: some View {
        if git.tab == .history, let repo = git.repo, let commit = git.commit {
            CommitDetailView(repo: repo, hash: commit).id(commit)
        } else if git.tab == .changes, let folder = git.folder, let file = git.copy?.files.first(where: { $0.path == git.file }) {
            ChangedFileView(folder: folder, file: file).id(file.path)
        } else {
            Text(git.tab == .history ? tr("Click a commit to see what changed.", "Klik satu commit untuk melihat apa yang berubah.")
                 : tr("Changed files are shown here.", "File yang berubah tampil di sini."))
                .font(.system(size: 14)).foregroundStyle(Theme.dim)
        }
    }
}

/// The project's name, which opens the list of the others, and below it the folder and branch.
private struct ProjectMenu: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    private var folders: [WorkItem] {
        (state.work?.items ?? []).filter { $0.repo == state.git.repo && $0.state != .missing }.sorted { $0.worktree.isMain && !$1.worktree.isMain }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Menu {
                ForEach(state.gitRepos, id: \.self) { repo in
                    Button(name(of: repo)) { state.git.open(repo: repo, folder: repo) }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(state.git.repo?.lastPathComponent ?? "Git")
                        .font(.system(size: layout.titleSize, weight: .bold)).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.dim)
                }
                .foregroundStyle(Theme.ink).contentShape(Rectangle())
            }
            .help(tr("Choose another project", "Pilih proyek lain"))
            Menu {
                ForEach(folders, id: \.worktree.path) { item in
                    Button((item.worktree.branch ?? tr("no branch", "tanpa branch")) + (item.worktree.isMain ? tr(" (project folder)", " (folder proyek)") : "")) {
                        state.git.open(repo: item.repo, folder: URL(fileURLWithPath: item.worktree.path))
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.branch").font(.system(size: 12, weight: .semibold))
                    Text(branch).lineLimit(1).truncationMode(.middle)
                    if folders.count > 1 { Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold)) }
                }
                .font(.system(size: 14.5)).foregroundStyle(Theme.dim).contentShape(Rectangle())
            }
            .help(tr("Choose a task of this project", "Pilih pekerjaan lain di proyek ini"))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .pointingHand()
    }

    private var branch: String {
        guard let copy = state.git.copy else {
            return folders.first { $0.worktree.path == state.git.folder?.path }?.worktree.branch ?? "…"
        }
        return copy.branch ?? tr("Not on any branch", "Tidak di branch mana pun")
    }

    /// With its folder, when two projects share a name.
    private func name(of repo: URL) -> String {
        let name = repo.lastPathComponent
        guard state.gitRepos.filter({ $0.lastPathComponent == name }).count > 1 else { return name }
        return name + " (" + (repo.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath + ")"
    }
}

private struct NoticeView: View {
    @Environment(AppState.self) private var state
    let notice: GitState.Notice

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            switch notice {
            case .done(let text):
                Image(systemName: "checkmark").foregroundStyle(Theme.green)
                Text(text).foregroundStyle(Theme.ink)
            case .problem(let text, let details):
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.amber)
                VStack(alignment: .leading, spacing: 6) {
                    Text(text).foregroundStyle(Theme.ink)
                    if let details {
                        ScrollView {
                            Text(details).font(.system(size: 11.5, design: .monospaced)).foregroundStyle(Theme.dim)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 110).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { state.git.notice = nil } label: { Image(systemName: "xmark").foregroundStyle(Theme.dim).contentShape(Rectangle()) }
                .buttonStyle(RowStyle()).accessibilityLabel(tr("Close", "Tutup"))
        }
        .font(.system(size: 13))
        .padding(12)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 9))
    }
}
