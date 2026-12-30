import AppKit
import PruneCore
import SwiftUI

struct WorkView: View {
    @Environment(AppState.self) private var state

    @Environment(\.layout) private var layout
    /// Kept here so that coming back from a folder shows the same list.
    @State private var filter: WorkFilter = .all

    // The header scrolls with the list, so both keep the same width when a scroll bar takes space.
    var body: some View {
        if let opened = state.openWork.first(where: { $0.worktree.path == state.openedWork }) {
            WorkDetailView(item: opened)
        } else if let folder = state.browser.path.last {
            FolderContentsView(folder: folder)
        } else if let opened = state.chosenRepos.first(where: { $0.worktree.path == state.openedWork }) {
            WorkDetailView(item: opened)
        } else {
            list
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                ScreenHeader(title: title, subtitle: subtitle) {
                    HStack(spacing: 8) {
                        ChooseFolderButton(isShort: layout.isCompact)
                        PullRequestButton()
                        Button {
                            Task { await state.scanWork() }
                        } label: {
                            if layout.isCompact {
                                Image(systemName: "arrow.clockwise")
                            } else {
                                Label(tr("Scan again", "Pindai ulang"), systemImage: "arrow.clockwise")
                            }
                        }
                        .help(tr("Scan again", "Pindai ulang"))
                        .accessibilityLabel(tr("Scan again", "Pindai ulang"))
                        .buttonStyle(QuietButtonStyle())
                        .disabled(state.isScanningWork)
                    }
                }
                if isSpecialCase {
                    specialContent.padding(.horizontal, layout.gutter)
                } else {
                    WorkCards(selection: $filter)
                        .padding(.horizontal, layout.gutter)
                    if filter != .folders, filter != .pullRequests { WorkFolderCards().padding(.horizontal, layout.gutter) }
                    SplitView {
                        filteredContent
                    } right: {
                        if filter == .folders { PlacesSidePanel() } else { WorkSidePanel() }
                    }
                    .padding(.horizontal, layout.gutter)
                }
            }
            .padding(.bottom, 48)
        }
    }

    private var isSpecialCase: Bool {
        state.work == nil
            || (!state.searchesHome && state.chosenRoots.isEmpty)
    }

    private var title: String {
        guard state.work != nil else { return tr("Work", "Pekerjaan") }
        if state.openWork.isEmpty {
            if !state.searchesHome, state.chosenRoots.isEmpty { return tr("No folder chosen", "Belum ada folder") }
            if !state.chosenRoots.isEmpty { return tr("Your folders", "Folder pilihanmu") }
            return state.folders.isEmpty ? tr("No open work", "Tidak ada pekerjaan terbuka")
                : tr("What you worked on lately", "Yang baru kamu kerjakan")
        }
        let projects = Set(state.openWork.map(\.repo)).count
        return counted(state.openWork.count, "open task", "pekerjaan terbuka") + tr(" in ", " di ") + counted(projects, "project", "proyek")
    }

    private var subtitle: String {
        if state.openWork.isEmpty, !state.chosenRoots.isEmpty {
            return tr("Projects and folders in the places you chose.", "Proyek dan folder di tempat yang kamu pilih.")
        }
        return state.openWork.isEmpty
            ? tr("Folders and files you changed in the last 30 days.", "Folder dan file yang kamu ubah dalam 30 hari terakhir.")
            : tr("Each task is a copy of a project (a git worktree) opened for one job.", "Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.")
    }

    @ViewBuilder private var specialContent: some View {
        if state.work == nil {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(tr("Looking for your projects…", "Mencari pekerjaan kamu…")).foregroundStyle(Theme.dim)
            }
        } else if !state.searchesHome, state.chosenRoots.isEmpty {
            Text(tr("No folder is chosen, so there is nothing to show. Choose one above.", "Belum ada folder yang dipilih, jadi belum ada yang bisa ditampilkan. Pilih dulu di atas."))
                .foregroundStyle(Theme.dim)
            SearchScope()
        }
    }

    private var nothingLately: some View {
        Text(tr("Nothing changed in Desktop, Documents or Downloads in the last 30 days, and no git project has an open worktree. Click Folders to look through them, or choose another folder above.",
                "Tidak ada yang berubah di Desktop, Documents, atau Downloads dalam 30 hari terakhir, dan tidak ada proyek git yang punya worktree terbuka. Klik kartu Folder untuk melihat isinya, atau pilih folder lain di atas."))
            .foregroundStyle(Theme.dim)
            .frame(maxWidth: 520, alignment: .leading)
    }

    @ViewBuilder private var filteredContent: some View {
        VStack(alignment: .leading, spacing: 32) {
            switch filter {
            case .all:
                PullRequestNotice()
                PullRequestList()
                servers
                let shown = WorkCategory.allCases.filter { category in state.shownWork.contains { $0.category() == category } }
                ForEach(shown, id: \.self) { category in
                    WorkGroupView(category: category, items: state.shownWork.filter { $0.category() == category }, saysWhen: category == shown.first)
                }
                MergedBranchList(items: state.projectsOnMergedBranch)
                if state.openWork.isEmpty, state.folders.isEmpty, state.chosenRoots.isEmpty, state.projectsOnMergedBranch.isEmpty { nothingLately }
                // They belong to no project, so not to a picked folder either.
                if state.workFolder == nil { folders }
            case .active, .needsCheck, .done:
                if filter == .active { servers }
                if let category = filter.category {
                    WorkGroupView(category: category, items: state.shownWork.filter { $0.category() == category }, saysWhen: true)
                }
            case .folders:
                PlacesView()
            case .pullRequests:
                PullRequestNotice()
                PullRequestList()
            }
        }
    }

    @ViewBuilder private var servers: some View {
        if !state.shownServers.isEmpty { ServerList(servers: state.shownServers) }
    }

    @ViewBuilder private var folders: some View {
        if state.chosenRoots.isEmpty {
            RecentFoldersView(folders: state.folders)
        } else {
            ForEach(state.chosenRoots, id: \.self) { ChosenFolderView(root: $0) }
            SearchScope()
        }
    }
}

private struct WorkGroupView: View {
    @Environment(AppState.self) private var state
    let category: WorkCategory
    let items: [WorkItem]
    /// Once per list is enough.
    let saysWhen: Bool

    private var note: String {
        switch category {
        case .active: tr("A program is using it, or it holds new work that is not merged yet.",
                          "Sedang dipakai program, atau ada pekerjaan baru yang belum digabung.")
        case .needsCheck: tr("Merged but still holding files of its own, left empty, or untouched for 30 days.",
                          "Sudah digabung tapi masih menyimpan file sendiri, dibiarkan kosong, atau 30 hari tidak disentuh.")
        case .done: tr("Everything is in the main version, and nothing exists only here.",
                          "Semuanya sudah ada di versi utama, dan tidak ada yang cuma ada di sini.")
        }
    }

    private func remark(now: Date) -> String {
        let count = category == .done ? tr("ticked ones are in the plan", "yang dicentang masuk rencana") : counted(items.count, "task", "pekerjaan")
        guard saysWhen, let checkedAt = state.checkedAt else { return count }
        let when = now.timeIntervalSince(checkedAt) < 60 ? tr("checked just now", "baru saja dicek") : tr("checked ", "dicek ") + ago(checkedAt, now: now)
        return count + ", " + when
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Turns "just now" into "1 minute ago" while the screen stays open.
            TimelineView(.periodic(from: .now, by: 20)) { time in
                GroupHeader(title: category.title, remark: remark(now: time.date), note: note,
                            refresh: .init(isRunning: state.isScanningWork) { Task { await state.checkWork() } })
            }
            ForEach(items, id: \.worktree.path) { item in
                WorkRow(item: item, category: category)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

/// Projects that can go back to their main branch. Only told: a click opens Git, where the user switches.
private struct MergedBranchList: View {
    @Environment(AppState.self) private var state
    let items: [WorkItem]

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                GroupHeader(title: tr("Projects on a merged branch", "Proyek di branch yang sudah digabung"), remark: counted(items.count, "project", "proyek"),
                            note: tr("The work on this branch is in the main version, but the project folder is still on it. Click one to switch branches in Git. Nothing here is deleted.",
                                     "Pekerjaan di branch ini sudah masuk versi utama, tapi folder proyeknya masih di branch itu. Klik untuk pindah branch di Git. Tidak ada yang dihapus di sini."))
                ForEach(items, id: \.worktree.path) { item in
                    Button { state.openGit(item) } label: {
                        TaskRow(symbol: "arrow.uturn.backward", tint: Theme.violet, title: item.displayName, subtitle: item.subtitle(short: false),
                                shortSubtitle: item.subtitle(short: true), place: NSString(string: item.worktree.path).abbreviatingWithTildeInPath,
                                reasonSymbol: "checkmark", reason: item.reason, size: nil)
                    }
                    .buttonStyle(RowStyle())
                    .help(item.worktree.path)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
    }
}

private struct WorkRow: View {
    @Environment(AppState.self) private var state
    let item: WorkItem
    let category: WorkCategory

    private var size: String? {
        state.storage?.worktrees[item.worktree.path].map(ByteFormat.gigabytes)
    }

    var body: some View {
        HStack(spacing: 4) {
            PlanTick(item: state.planItem(item), blocker: category == .done ? nil : item.removalBlocker)
            row
        }
    }

    private var row: some View {
        Button { state.open(item) } label: {
            TaskRow(symbol: category.symbol, tint: category.tint, title: item.displayName,
                    subtitle: item.subtitle(short: false, namesFolder: false), shortSubtitle: item.subtitle(short: true, namesFolder: false),
                    place: NSString(string: item.worktree.path).abbreviatingWithTildeInPath,
                    reasonSymbol: category.reasonSymbol, reason: item.reason, size: size)
        }
            .buttonStyle(RowStyle())
            .help(item.worktree.path)
            .contextMenu { menu }
    }

    @ViewBuilder private var menu: some View {
        Button(tr("Show in Finder", "Tampilkan di Finder")) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.worktree.path)])
        }
        .disabled(item.state == .missing)
        Button(tr("Commits and changes", "Commit dan perubahan")) { state.openGit(item) }.disabled(item.state == .missing)
        OpenInItems(folder: URL(fileURLWithPath: item.worktree.path)).disabled(item.state == .missing)
        Button(tr("Copy branch name", "Salin nama branch")) { copy(item.worktree.branch ?? "") }
            .disabled(item.worktree.branch == nil)
        Button(tr("Copy folder path", "Salin lokasi folder")) { copy(item.worktree.path) }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// The check box in front of a row. The plan at the bottom removes what is ticked, after asking.
struct PlanTick: View {
    @Environment(AppState.self) private var state
    let item: PlanItem
    /// Why it cannot be picked now.
    var blocker: String?

    var body: some View {
        let ticked = blocker == nil && state.storage != nil && state.isPlanned(item)
        Button { state.toggle(item) } label: {
            CheckBox(isOn: ticked).opacity(blocker == nil ? 1 : 0.35)
                .padding(.vertical, 12).padding(.trailing, 10).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .disabled(blocker != nil || state.storage == nil || state.isRunningPlan)
        .help(blocker ?? (ticked ? tr("In the plan. Click to keep it.", "Ada di rencana. Klik untuk menyimpannya.") : tr("Add to plan", "Masukkan ke rencana")))
        .accessibilityLabel(tr("Delete \(item.name)", "Hapus \(item.name)"))
        .accessibilityAddTraits(ticked ? .isSelected : [])
    }
}

/// One line of work: icon, name, what is going on, size.
struct TaskRow: View {
    @Environment(\.layout) private var layout
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let shortSubtitle: String
    /// Where its folder is.
    var place: String?
    let reasonSymbol: String
    let reason: String
    let size: String?

    // One layout for every width. Trying several per row made long lists freeze the app.
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(layout.isCompact ? shortSubtitle : subtitle)
                    .font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
                if let place {
                    // The end tells one copy from another, so a long one loses its middle.
                    Text(place).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: reasonSymbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(reason).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    if layout.isCompact, let size {
                        Text(size).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .frame(minWidth: 200, maxWidth: layout.reason, alignment: .leading)
            if !layout.isCompact {
                Text(size ?? "").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 70, alignment: .trailing)
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faint)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

// MARK: - Wording

extension WorkCategory {
    var title: String {
        switch self {
        case .active: tr("In progress", "Sedang dikerjakan")
        case .done: tr("Finished, safe to delete", "Selesai, aman dihapus")
        case .needsCheck: tr("Needs a look", "Perlu dicek dulu")
        }
    }

    var symbol: String {
        switch self {
        case .active: "arrow.triangle.branch"
        case .done: "checkmark"
        case .needsCheck: "lock"
        }
    }

    var reasonSymbol: String {
        switch self {
        case .active: "pencil"
        case .done: "checkmark"
        case .needsCheck: "clock"
        }
    }

    var tint: Color {
        switch self {
        case .active: Theme.blue
        case .done: Theme.green
        case .needsCheck: Theme.amber
        }
    }
}

extension PullRequest {
    /// The one thing about it that matters most now.
    func summary(head: String) -> String {
        let what = switch state {
        case .merged: self.head != head ? tr("merged, newer commits here", "digabung, ada commit baru di sini")
            : isInMain ? tr("merged", "sudah digabung") : tr("merged into ", "digabung ke ") + base
        case .closed: tr("closed without merging", "ditutup tanpa digabung")
        case .draft: tr("is a draft", "masih draf")
        case .open:
            hasFailedChecks ? tr("has failed checks", "gagal di pemeriksaan otomatis")
                : changesRequested ? tr("needs changes", "minta diperbaiki")
                : isApproved ? tr("approved", "sudah disetujui") : tr("waits for review", "menunggu review")
        }
        return "PR #\(number) " + what
    }
}

extension WorkItem {
    /// "fix/invoice-total" reads as "Invoice total".
    var displayName: String {
        if worktree.isMain { return repo.lastPathComponent }
        guard let branch = worktree.branch else { return URL(fileURLWithPath: worktree.path).lastPathComponent }
        let words = (branch.split(separator: "/").last.map(String.init) ?? branch)
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    func subtitle(short: Bool, namesFolder: Bool = true) -> String {
        var text = worktree.isMain ? worktree.branch ?? tr("no branch", "tanpa branch") : repo.lastPathComponent
        // The title is the branch, and people look for the folder they see in Finder.
        let folder = URL(fileURLWithPath: worktree.path).lastPathComponent
        if namesFolder, !worktree.isMain, folder != repo.lastPathComponent, worktree.branch != nil { text += ", folder " + folder }
        if let lastCommit {
            text += (short ? ", " : tr(", last commit ", ", commit terakhir ")) + ago(lastCommit)
        }
        return text
    }

    /// Nil when the user may pick it by hand.
    var removalBlocker: String? {
        if canBeRemoved { return nil }
        if worktree.isMain { return tr("This is the project itself", "Ini proyeknya sendiri") }
        if let server = servers.first { return tr("Stop the server on \(server.portText) first", "Hentikan dulu server di \(server.portText)") }
        if let program = runningProgram { return tr("Close \(ProgramName.friendly(program)) first", "Tutup dulu \(ProgramName.friendly(program))") }
        return worktree.isLocked ? tr("Locked with git worktree lock", "Dikunci dengan git worktree lock") : tr("The folder is gone", "Foldernya sudah tidak ada")
    }

    var reason: String {
        let unsaved: String? = switch uncommittedFiles {
        case nil: tr("changes cannot be read", "perubahan tidak bisa dibaca")
        case 0?: nil
        case let count?: counted(count, "uncommitted file", "file belum di-commit")
        }
        let use = servers.first.map { tr("server on ", "server jalan di ") + $0.portText } ?? runningProgram.map { tr("in use by ", "dipakai ") + ProgramName.friendly($0) }
        // Both, because work that is not committed matters more than who has the folder open.
        if let use { return unsaved.map { $0 + ", " + use } ?? use.prefix(1).uppercased() + use.dropFirst() }
        if hasOnlyMainFiles, let unsaved { return unsaved + tr(", all already in the main version", ", semuanya sudah ada di versi utama") }
        if isMergedOnGitHub, let pullRequest {
            let merged = "PR #\(pullRequest.number)" + tr(" merged", " sudah digabung")
            if let unsaved { return merged + ", " + unsaved }
            if localOnlyFiles != [] { return merged + tr(", local files not copied", ", file lokal belum disalin") }
            return worktree.isLocked ? merged + tr(", but locked", ", tapi dikunci") : merged
        }
        switch state {
        case .missing: return tr("The folder is gone", "Foldernya sudah tidak ada")
        case .main where branchToReturnTo != nil:
            let back = branchToReturnTo ?? ""
            let merged = pullRequest.flatMap { $0.isInMain && $0.head == worktree.head ? $0 : nil }.map { "PR #\($0.number)" + tr(" merged", " sudah digabung") } ?? tr("Branch merged", "Branch sudah digabung")
            return merged + (unsaved.map { ", " + $0 } ?? tr(", you can switch to \(back)", ", bisa pindah ke \(back)"))
        case .main: return unsaved ?? tr("Everything is committed", "Semua sudah di-commit")
        case .merged:
            if let unsaved { return tr("Merged, \(unsaved)", "Sudah digabung, \(unsaved)") }
            if worktree.isLocked { return tr("Merged, but locked", "Sudah digabung, tapi dikunci") }
            guard let files = localOnlyFiles else { return tr("Merged, local files cannot be read", "Sudah digabung, file lokal tidak bisa dibaca") }
            guard let first = files.first else { return tr("Merged into the main version", "Sudah digabung ke versi utama") }
            return tr("Local files not copied: ", "File lokal belum disalin: ") + first
                + (files.count > 1 ? tr(" and \(files.count - 1) more", " dan \(files.count - 1) lagi") : "")
        case .noCommits:
            if isLeftEmpty(now: Date()), let createdAt {
                return tr("Empty, made ", "Kosong, dibuat ") + ago(createdAt)
                    + (localOnlyFiles == [] ? "" : tr(", with local files", ", ada file lokal"))
            }
            return unsaved ?? tr("Just made, no changes yet", "Baru dibuat, belum ada perubahan")
        case .detached:
            let more = unsaved.map { ", " + $0 } ?? ""
            if isDetachedMergedOnGitHub, let pullRequest { return "PR #\(pullRequest.number)" + tr(" merged", " sudah digabung") + more }
            switch holder {
            case .main: return tr("Everything committed is in the main version", "Semua commit-nya sudah ada di versi utama") + more
            case .branch(let name): return tr("Same commits as branch ", "Commit-nya sama dengan branch ") + name + more
            case nil: return tr("Not on any branch", "Tidak di branch mana pun") + (unsaved == nil && isStale(now: Date()) ? tr(", untouched for long", ", lama tidak disentuh") : more)
            }
        case .unmerged(let ahead):
            if isStale(now: Date()) { return tr("Not merged, untouched for long", "Belum digabung, lama tidak disentuh") }
            if let unsaved { return unsaved }
            if let pullRequest { return pullRequest.summary(head: worktree.head) }
            return ahead.map { counted($0, "change", "perubahan") + tr(" not merged", " belum digabung") } ?? tr("Not merged", "Belum digabung")
        }
    }
}
