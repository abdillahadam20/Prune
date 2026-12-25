import AppKit
import PruneCore
import SwiftUI

/// How far a folder without git is. Only dates and the user's own mark can tell.
enum FolderProgress: CaseIterable {
    case active, untouched, finished

    var title: String {
        switch self {
        case .active: tr("In progress", "Sedang dikerjakan")
        case .untouched: tr("Untouched for a month", "Lama tidak disentuh")
        case .finished: tr("Finished", "Selesai")
        }
    }

    var note: String {
        switch self {
        case .active: tr("Changed in the last 30 days.",
                          "Berubah dalam 30 hari terakhir.")
        case .untouched: tr("Nothing changed here for over 30 days. Look inside before you delete anything.",
                          "Lebih dari 30 hari tidak ada yang berubah. Lihat isinya dulu sebelum menghapus.")
        case .finished: tr("You marked these as finished. Tick the ones that may go. If a file changes, the folder goes back to in progress.",
                          "Kamu sudah menandainya selesai. Centang yang boleh dihapus. Kalau ada file yang berubah, foldernya kembali ke sedang dikerjakan.")
        }
    }

    var tint: Color {
        switch self {
        case .active: Theme.blue
        case .untouched: Theme.amber
        case .finished: Theme.green
        }
    }
}

enum FolderPanel {
    /// Empty when the user cancels.
    @MainActor static func pick() -> [URL] {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.prompt = tr("Check this folder", "Cek folder ini")
        panel.message = tr("Prune shows what is inside. Nothing is deleted unless you tick it and confirm.", "Prune menampilkan isinya. Tidak ada yang dihapus kecuali kamu centang dan konfirmasi.")
        return panel.runModal() == .OK ? panel.urls : []
    }
}

/// Switches between looking everywhere and only in the chosen folders.
struct SearchScope: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 6) {
            Text(state.searchesHome ? tr("Git projects are looked for in your whole home folder.", "Proyek git dicari di seluruh folder home.")
                : tr("Work is looked for only in the folders you chose.", "Pekerjaan hanya dicari di folder yang kamu pilih."))
                .foregroundStyle(Theme.dim)
            Button { Task { await state.setSearchesHome(!state.searchesHome) } } label: {
                Text(state.searchesHome ? tr("Only check my folders", "Cek folder saya saja") : tr("Search everywhere", "Cari di semua tempat"))
                    .fontWeight(.semibold).foregroundStyle(Theme.accent).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .disabled(state.isScanningWork)
        }
        .font(.system(size: 13))
    }
}

struct ChooseFolderButton: View {
    @Environment(AppState.self) private var state
    /// In the Work header the symbol alone is enough, so the buttons fit next to the title.
    var isShort = false

    var body: some View {
        Button {
            let folders = FolderPanel.pick()
            Task { await state.choose(folders) }
        } label: {
            if isShort {
                Image(systemName: "folder.badge.plus")
            } else {
                Label(tr("Choose folder", "Pilih folder"), systemImage: "folder.badge.plus")
            }
        }
        .help(tr("Choose folder", "Pilih folder"))
        .accessibilityLabel(tr("Choose folder", "Pilih folder"))
        .buttonStyle(QuietButtonStyle())
    }
}

/// Shown until the user chooses folders: what changed lately in the usual places.
struct RecentFoldersView: View {
    @Environment(AppState.self) private var state
    let folders: [FolderWork]

    var body: some View {
        let active = folders.filter { state.progress(of: $0) == .active }
        let finished = folders.filter { state.progress(of: $0) == .finished }
        if !active.isEmpty {
            FolderRows(title: tr("Folders that changed lately", "Folder yang baru berubah"), remark: tr("last 30 days", "30 hari terakhir"),
                       note: tr("Folders in Desktop, Documents and Downloads with files that changed lately. Prune cannot know which ones you still need, so nothing is ticked. Click one to look inside or mark it as finished.",
                          "Folder di Desktop, Documents, dan Downloads yang isinya baru berubah. Prune tidak tahu mana yang masih kamu butuhkan, jadi tidak ada yang dicentang. Klik satu untuk melihat isinya atau menandainya selesai."),
                       folders: active)
        }
        if !finished.isEmpty {
            FolderRows(title: FolderProgress.finished.title, remark: counted(finished.count, "folder", "folder"), note: FolderProgress.finished.note, folders: finished)
        }
    }
}

/// One folder the user chose. Prune works out by itself which parts are git projects.
struct ChosenFolderView: View {
    @Environment(AppState.self) private var state
    let root: URL

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 10) {
                Image(systemName: "folder.fill").font(.system(size: 17)).foregroundStyle(Theme.blue)
                Text(root.lastPathComponent).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.ink)
                Text((root.path as NSString).abbreviatingWithTildeInPath).font(.system(size: 13)).foregroundStyle(Theme.dim)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                Button { state.stopChecking(root) } label: {
                    Text(tr("Remove from list", "Keluarkan dari daftar")).font(.system(size: 13)).foregroundStyle(Theme.dim)
                        .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .help(tr("Prune stops checking it. The folder itself stays where it is.", "Prune berhenti mengeceknya. Foldernya tetap ada di tempatnya."))
                .fixedSize()
            }
            .lineLimit(1)
            if let found = state.chosen[root] { groups(found) } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(tr("Reading this folder…", "Membaca folder ini…")).foregroundStyle(Theme.dim)
                }
            }
        }
        .padding(.top, 8)
    }

    @ViewBuilder private func groups(_ found: ChosenFolder) -> some View {
        if !found.isReachable {
            message(tr("This folder cannot be found. It was moved, or its disk is not connected.", "Folder ini tidak ditemukan. Mungkin sudah dipindah, atau disknya belum tersambung."))
        } else if found.repos.isEmpty, found.folders.isEmpty {
            message(tr("There is nothing in this folder that Prune can show as work.", "Tidak ada isi folder ini yang bisa ditampilkan sebagai pekerjaan."))
        } else {
            ForEach(FolderProgress.allCases, id: \.self) { progress in
                let repos = found.repos.filter { ($0.isStale(now: Date()) ? .untouched : .active) == progress }
                    .sorted { ($0.lastCommit ?? .distantPast) > ($1.lastCommit ?? .distantPast) }
                let folders = found.folders.filter { state.progress(of: $0) == progress }
                if !repos.isEmpty || !folders.isEmpty {
                    FolderRows(title: progress.title, remark: remark(repos.count, folders.count), note: progress.note, repos: repos, folders: folders)
                }
            }
        }
    }

    private func remark(_ repos: Int, _ folders: Int) -> String {
        [repos > 0 ? counted(repos, "git project", "proyek git") : nil, folders > 0 ? counted(folders, "folder", "folder") : nil]
            .compactMap { $0 }.joined(separator: ", ")
    }

    private func message(_ text: String) -> some View {
        Text(text).font(.system(size: 14)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
    }
}

/// Git projects first, then plain folders, in the same row shape as tasks.
private struct FolderRows: View {
    @Environment(AppState.self) private var state
    let title: String
    let remark: String
    let note: String
    var repos: [WorkItem] = []
    let folders: [FolderWork]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: remark, note: note)
            ForEach(repos, id: \.worktree.path) { repo in
                let clean = repo.uncommittedFiles == 0 && repo.runningProgram == nil
                HStack(spacing: 4) {
                    PlanTick(item: state.planItem(repo), blocker: repo.removalBlocker)
                    Button { state.open(repo) } label: {
                        TaskRow(symbol: "arrow.triangle.branch", tint: Theme.violet, title: repo.displayName,
                                subtitle: repo.subtitle(short: false), shortSubtitle: repo.subtitle(short: true),
                                reasonSymbol: clean ? "checkmark" : "pencil", reason: repo.reason,
                                size: state.storage?.worktrees[repo.worktree.path].map(ByteFormat.gigabytes))
                    }
                    .buttonStyle(RowStyle())
                    .help(repo.worktree.path)
                }
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            ForEach(folders, id: \.url) { folder in
                let progress = state.progress(of: folder)
                HStack(spacing: 4) {
                    PlanTick(item: state.planItem(folder))
                    Button { state.open(folder) } label: {
                        TaskRow(symbol: progress == .finished ? "checkmark" : folder.symbol, tint: progress.tint, title: folder.name,
                                subtitle: folder.subtitle, shortSubtitle: folder.changed,
                                reasonSymbol: "doc", reason: tr("latest: ", "terbaru: ") + (folder.latest.path as NSString).lastPathComponent,
                                size: ByteFormat.gigabytes(folder.bytes))
                    }
                    .buttonStyle(RowStyle())
                    .help(folder.url.path)
                    .contextMenu {
                        Button(tr("Show in Finder", "Tampilkan di Finder"), action: folder.showInFinder)
                        Button(progress == .finished ? tr("Not finished after all", "Ternyata belum selesai") : tr("Mark as finished", "Tandai selesai")) {
                            state.setFinished(folder, progress != .finished)
                        }
                    }
                }
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

extension FolderWork {
    var name: String {
        isLoose ? tr("Loose files in \(url.lastPathComponent)", "File lepas di \(url.lastPathComponent)") : url.lastPathComponent
    }

    var symbol: String { isLoose ? "doc.on.doc" : "folder" }

    var subtitle: String {
        isLoose ? changed : url.deletingLastPathComponent().lastPathComponent + tr(", changed ", ", diubah ") + ago(latest.changedAt)
    }

    var changed: String { tr("Changed ", "Diubah ") + ago(latest.changedAt) }

    func showInFinder() { NSWorkspace.shared.open(url) }
}
