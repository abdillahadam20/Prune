import PruneCore
import SwiftUI

/// What the branch button and its panel both need, so neither keeps its own copy.
extension AppState {
    /// The project's open folders, the main one first.
    var branchFolders: [WorkItem] {
        (work?.items ?? []).filter { $0.repo == git.repo && $0.state != .missing }
            .sorted { $0.worktree.isMain && !$1.worktree.isMain }
    }

    /// A branch open in another folder cannot be taken twice, so it is left out.
    var branchOffers: [Branch] { git.branches.filter { $0.folder == nil } }

    /// Nothing may change the folder while git is busy, before it is read, or in the middle of a merge.
    var isBranchBlocked: Bool { git.running != nil || git.copy == nil || git.copy?.isUnfinished == true }

    /// A new branch starts where the folder is now.
    var branchFrom: String { git.copy?.branch ?? tr("the current commit", "commit yang sekarang") }
}

/// The searchable list of open folders and branches that the branch button opens.
struct BranchPicker: View {
    @Environment(AppState.self) private var state
    @State private var query = ""

    let onOpen: (WorkItem) -> Void
    let onSwitch: (Branch) -> Void
    let onCreate: (String) -> Void
    let onName: () -> Void

    private var git: GitState { state.git }

    var body: some View {
        let contents = contents()
        PickerPanel(prompt: tr("Search, or name a new branch", "Cari, atau beri nama branch baru"),
                    query: $query, onSubmit: { choose(contents) }) {
            if contents.groups.isEmpty {
                Text(tr("No branch matches.", "Tidak ada branch yang cocok."))
                    .font(.system(size: 13)).foregroundStyle(Theme.dim).padding(10)
            } else {
                if state.git.copy?.isUnfinished == true {
                    Text(tr("Finish the merge or rebase in this folder first.",
                            "Selesaikan dulu merge atau rebase di folder ini."))
                        .font(.system(size: 13)).foregroundStyle(Theme.dim).padding(10)
                }
                ForEach(contents.groups) { group in
                    if let title = group.title { PickerHeader(title: title) }
                    ForEach(group.rows) { row in
                        PickerRow(symbol: row.symbol, title: row.title, subtitle: row.subtitle,
                                  note: row.note, isCurrent: row.isCurrent, action: row.action)
                    }
                    .disabled(group.isBlocked)
                    .opacity(group.isBlocked ? 0.5 : 1)
                }
            }
        }
    }
}

extension BranchPicker {
    fileprivate struct Row: Identifiable {
        let id: String
        let symbol: String
        let title: String
        var subtitle: String?
        var note: String?
        var isCurrent = false
        let action: () -> Void
    }

    fileprivate struct Group: Identifiable {
        let title: String?
        let rows: [Row]
        var isBlocked = false
        var id: String { title ?? "new" }
    }

    /// Built once per body: the rows, and what Return takes from them.
    fileprivate struct Contents {
        var groups: [Group] = []
        var firstOpen: WorkItem?
        var firstOffer: Branch?
    }

    /// What the typed text can become, if anything.
    private enum NewBranch {
        case name
        case create(String)
        case none
    }

    private var newBranch: NewBranch {
        let typed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return .name }
        let name = BranchScanner.name(from: typed)
        guard !name.isEmpty else { return .none }
        let taken = git.branches.contains { $0.name.caseInsensitiveCompare(name) == .orderedSame }
        return taken ? .none : .create(typed)
    }

    private func contents() -> Contents {
        var contents = Contents()
        let blocked = state.isBranchBlocked

        switch newBranch {
        case .none:
            break
        case .name:
            contents.groups.append(Group(title: nil,
                                         rows: [Row(id: "new", symbol: "plus", title: tr("New branch…", "Branch baru…")) { onName() }],
                                         isBlocked: blocked))
        case .create(let typed):
            let name = BranchScanner.name(from: typed)
            let from = state.branchFrom
            contents.groups.append(Group(title: nil,
                                         rows: [Row(id: "new", symbol: "plus", title: tr("Create \(name)", "Buat \(name)"),
                                                    subtitle: tr("Starts from \(from)", "Dimulai dari \(from)")) { onCreate(typed) }],
                                         isBlocked: blocked))
        }

        let folders = state.branchFolders.filter { ProjectSearch.matches(text(of: $0), query: query) }
        if !folders.isEmpty {
            contents.firstOpen = folders.first
            contents.groups.append(Group(title: tr("Open folders", "Folder yang terbuka"), rows: folders.map(row(for:))))
        }

        let offers = state.branchOffers.filter { ProjectSearch.matches($0.name, query: query) }
        if !offers.isEmpty {
            contents.firstOffer = offers.first
            contents.groups.append(Group(title: tr("Switch this folder to", "Pindahkan folder ini ke"),
                                         rows: offers.map(row(for:)), isBlocked: blocked))
        }
        return contents
    }

    private func text(of item: WorkItem) -> String {
        (item.worktree.branch ?? "") + " " + (item.worktree.path as NSString).abbreviatingWithTildeInPath
    }

    private func row(for item: WorkItem) -> Row {
        let changed = item.uncommittedFiles ?? 0
        return Row(id: item.worktree.path,
                   symbol: "folder",
                   title: item.worktree.branch ?? tr("no branch", "tanpa branch"),
                   subtitle: item.worktree.isMain ? tr("Project folder", "Folder proyek")
                       : (item.worktree.path as NSString).abbreviatingWithTildeInPath,
                   note: changed > 0 ? counted(changed, "changed file", "file berubah") : item.lastCommit.map { ago($0) },
                   isCurrent: item.worktree.path == git.folder?.path) { onOpen(item) }
    }

    private func row(for branch: Branch) -> Row {
        Row(id: branch.name,
            symbol: branch.remote == nil ? "arrow.triangle.branch" : "cloud",
            title: branch.name,
            subtitle: branch.remote == nil ? nil : tr("Only on the server", "Hanya ada di server"),
            note: ago(branch.date)) { onSwitch(branch) }
    }

    /// Return takes the first open folder, then the first branch, then the new name. An empty query names one instead.
    private func choose(_ contents: Contents) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if let folder = contents.firstOpen { return onOpen(folder) }
        guard !state.isBranchBlocked else { return }
        if let offer = contents.firstOffer { return onSwitch(offer) }
        guard case .create(let typed) = newBranch else { return }
        onCreate(typed)
    }
}
