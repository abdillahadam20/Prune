import AppKit
import PruneCore
import SwiftUI
import UniformTypeIdentifiers

/// One task: what it is, what is going on in it, and whether it can go.
struct WorkDetailView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let item: WorkItem
    @State private var details: WorkDetails?

    private var category: WorkCategory { item.category() }
    private var folder: URL { URL(fileURLWithPath: item.worktree.path) }
    private var bytes: Int64? { state.storage?.worktrees[item.worktree.path] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 18) {
                    BackLink(title: tr("All work", "Semua pekerjaan")) { state.openedWork = nil }
                    DetailHeader(pill: item.worktree.isMain ? tr("Git project", "Proyek git") : category.title, symbol: category.symbol,
                                 tint: item.worktree.isMain ? Theme.violet : category.tint,
                                 title: item.displayName, subtitle: item.subtitle(short: false),
                                 statement: item.statement, advice: item.advice(bytes: bytes, localFiles: details?.localFiles ?? []))
                }
                facts
                buttons
                if !item.servers.isEmpty { ServerList(servers: item.servers.map { ($0, item) }) }
                if let details {
                    if !details.localFiles.isEmpty {
                        DetailList(title: tr("Local files that exist only here", "File lokal yang hanya ada di sini"), lines: details.localFiles.map { .init(text: $0.path, note: $0.kind.note) })
                    }
                    if let files = details.files, !files.isEmpty {
                        DetailList(title: tr("Not committed yet", "Belum di-commit"), lines: files.map { .init(text: $0.path, note: $0.kind.title) })
                    }
                    if !details.commits.isEmpty {
                        DetailList(title: item.worktree.isMain ? tr("Latest commits", "Commit terakhir") : tr("Commits in this task", "Commit di pekerjaan ini"), lines: details.commits.map { .init(text: $0.subject, note: ago($0.date)) })
                    }
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 30)
            .padding(.bottom, 48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Read again whenever a new scan sees something different.
        .task(id: item) {
            let item = item
            details = await Task.detached(priority: .userInitiated) { WorkDetailsScanner.details(of: item) }.value
        }
    }

    private var facts: some View {
        let running = details?.programs.map(ProgramName.friendly) ?? []
        let unsaved = item.uncommittedFiles.map { $0 == 0 ? tr("None", "Tidak ada") : counted($0, "file", "file") } ?? tr("Cannot be read", "Tidak bisa dibaca")
        return FactGrid {
            Fact("arrow.triangle.branch", tr("Branch", "Nama branch"), item.worktree.branch ?? tr("None", "Tidak ada"))
            if let pull = item.pullRequest { Fact("arrow.triangle.pull", "Pull request", pull.summary(head: item.worktree.head)) }
            Fact("folder", "Folder", (item.worktree.path as NSString).abbreviatingWithTildeInPath)
            Fact("internaldrive", tr("Size", "Ukuran"), bytes.map(ByteFormat.gigabytes) ?? "…")
            Fact("pencil", tr("Uncommitted", "Belum di-commit"), unsaved)
            Fact("bolt", tr("Running now", "Yang sedang jalan"), details == nil ? "…" : running.isEmpty ? tr("Nothing", "Tidak ada") : running.joined(separator: ", "))
            Fact("clock", tr("Created", "Dibuat"), details == nil ? "…" : details?.createdAt.map { ago($0) } ?? tr("Unknown", "Tidak diketahui"))
        }
    }

    /// The plan button drops to its own line when the window is narrow.
    private var buttons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) { openButtons; Spacer(minLength: 0); planButton }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) { openButtons }
                planButton
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) { folderButtons }
                HStack(spacing: 12) { otherButtons }
                planButton
            }
        }
    }

    @ViewBuilder private var openButtons: some View {
        folderButtons
        otherButtons
    }

    @ViewBuilder private var folderButtons: some View {
        if item.state != .missing {
            ActionButton(title: tr("Show in Finder", "Tampilkan di Finder"), symbol: "folder") { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
            ActionButton(title: tr("Open in terminal", "Buka di terminal"), symbol: "terminal", action: openTerminal)
        }
    }

    @ViewBuilder private var otherButtons: some View {
        if item.state != .missing {
            ActionButton(title: tr("Commits and changes", "Commit dan perubahan"), symbol: Section.git.symbol) { state.openGit(item) }
            OpenInMenu(folder: folder)
            if let pull = item.pullRequest {
                ActionButton(title: tr("Open PR", "Buka PR"), symbol: "arrow.up.right") { NSWorkspace.shared.open(pull.url) }
            }
        }
    }

    @ViewBuilder private var planButton: some View {
        if category == .done || item.canBeRemoved { PlanButton(item: state.planItem(item), prominent: category == .done) }
    }

    /// The app the user chose for shell scripts, which is their own terminal, or else Terminal.
    private func openTerminal() {
        let app = NSWorkspace.shared.urlForApplication(toOpen: .unixExecutable)
            ?? URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        NSWorkspace.shared.open([folder], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration())
    }
}

struct PlanButton: View {
    @Environment(AppState.self) private var state
    let item: PlanItem
    /// Only for what is safe to delete.
    var prominent = false

    var body: some View {
        let planned = state.isPlanned(item)
        ActionButton(title: planned ? tr("In the plan", "Ada di rencana") : tr("Add to plan", "Masukkan ke rencana"),
                     symbol: planned ? "checkmark" : "plus", prominent: prominent && !planned) { state.toggle(item) }
            .disabled(state.isRunningPlan)
            .help(planned ? tr("Click to take it out of the plan", "Klik untuk mengeluarkannya dari rencana") : "")
    }
}

extension WorkDetails.ChangedFile.Kind {
    var title: String {
        switch self {
        case .added: tr("new", "baru")
        case .changed: tr("changed", "diubah")
        case .deleted: tr("deleted", "dihapus")
        }
    }
}

// MARK: - Wording

private extension LocalFile.Kind {
    var note: String {
        switch self {
        case .rebuilt: tr("Build files, made again when needed", "Hasil build, dibuat lagi saat dibutuhkan")
        case .settings: tr("Settings, may hold passwords", "Pengaturan, bisa berisi password")
        case .key: tr("Key or certificate, keep a copy", "Kunci atau sertifikat, simpan salinannya")
        case .database: tr("Database, may hold your data", "Database, bisa berisi datamu")
        case .tool: tr("Settings of an editor or AI tool", "Pengaturan editor atau AI")
        case .unknown: tr("Not known to Prune, look inside first", "Prune tidak mengenalnya, cek dulu isinya")
        }
    }
}

private extension WorkItem {
    var statement: String {
        if let program = runningProgram {
            return tr("\(ProgramName.friendly(program)) is working here right now.", "\(ProgramName.friendly(program)) sedang bekerja di sini.")
        }
        if worktree.isMain {
            return uncommittedFiles == 0 && branchToReturnTo == nil ? tr("Everything in this project is committed.", "Semua isi proyek ini sudah di-commit.") : reason + "."
        }
        switch category() {
        case .done:
            return state == .missing
                ? tr("The folder is gone, only git's record is left.", "Foldernya sudah tidak ada, tinggal catatannya di git.")
                : tr("Everything in this task is already in the main version.", "Semua perubahan di pekerjaan ini sudah masuk ke versi utama.")
        case .active: return tr("This task is still in progress.", "Pekerjaan ini masih berjalan.")
        case .needsCheck: return reason + "."
        }
    }

    /// What deleting would mean, or what has to happen first.
    func advice(bytes: Int64?, localFiles: [LocalFile]) -> String {
        if worktree.isMain {
            return tr("This is the project itself, so Prune only shows it. Extra copies made for one task are listed separately.",
                      "Ini proyeknya sendiri, jadi Prune hanya menampilkannya. Salinan untuk tugas tertentu muncul terpisah.")
        }
        if !servers.isEmpty {
            return tr("It cannot be deleted while its server runs. Stop the server below first.", "Tidak bisa dihapus selama server-nya masih jalan. Hentikan dulu server di bawah.")
        }
        if runningProgram != nil {
            return tr("It cannot be deleted while a program uses it. Close the program first, then scan again.",
                      "Tidak bisa dihapus selama masih dipakai. Tutup programnya dulu, lalu pindai ulang.")
        }
        if category() == .done {
            let size = ByteFormat.gigabytes(bytes ?? 0)
            if isMergedOnGitHub {
                return tr("GitHub merged exactly these commits. Deleting the task frees \(size) once you run the plan, and the branch is kept.",
                          "GitHub sudah menggabungkan persis commit ini. Menghapusnya membebaskan \(size) setelah rencana dijalankan, dan branch-nya tetap disimpan.")
            }
            return tr("Deleting it loses nothing and frees \(size) once you run the plan.",
                      "Menghapusnya tidak menghilangkan apa pun, dan membebaskan \(size) setelah rencana dijalankan.")
        }
        if hasOnlyMainFiles, localOnlyFiles == [] {
            return tr("Every uncommitted file here was in the main version exactly like this, so git still has it. Prune does not tick it for you. Add it to the plan if it may go.",
                      "Semua file yang belum di-commit di sini pernah ada di versi utama persis seperti ini, jadi git masih menyimpannya. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau boleh dihapus.")
        }
        if isLeftEmpty(now: Date()) {
            return localOnlyFiles == []
                ? tr("Nobody committed or changed anything here. Add it to the plan if you no longer need it.", "Belum ada commit atau perubahan di sini. Masukkan ke rencana kalau sudah tidak dibutuhkan.")
                : tr("Nobody committed anything here, but the files below exist only in this folder. Copy what you need first.", "Belum ada commit di sini, tapi file di bawah ini hanya ada di folder ini. Salin dulu yang kamu butuhkan.")
        }
        if uncommittedFiles != 0 {
            return tr("It has changes that are not committed, so Prune does not tick it for you. Commit them first, or add it to the plan if they may go.",
                      "Masih ada perubahan yang belum di-commit, jadi Prune tidak mencentangnya sendiri. Commit dulu, atau masukkan ke rencana kalau boleh hilang.")
        }
        if worktree.isLocked {
            return tr("Someone locked it with git worktree lock. Unlock it there first.", "Dikunci dengan git worktree lock. Buka dulu kuncinya di git.")
        }
        if isMerged, !localFiles.isEmpty, localFiles.allSatisfy({ $0.kind == .rebuilt }) {
            return tr("The code is merged, and the files below are only build files that the project makes again. Prune does not tick it for you. Add it to the plan if it may go.",
                      "Kodenya sudah digabung, dan file di bawah ini cuma hasil build yang bisa dibuat lagi. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau boleh dihapus.")
        }
        if isMerged {
            return tr("The code is merged, but the files below are not in git and differ from your main folder. Deleting the task would lose them. Copy what you need to the main folder, then scan again.",
                      "Kodenya sudah digabung, tapi file di bawah ini tidak ada di git dan berbeda dengan yang di folder utama. Kalau pekerjaan ini dihapus, file itu hilang. Salin yang kamu butuhkan ke folder utama, lalu pindai ulang.")
        }
        if state == .detached {
            if isDetachedInMain {
                return localOnlyFiles == []
                    ? tr("It has no branch of its own, and the main version already has its commits. Prune does not tick it for you. Add it to the plan if you no longer need it.",
                         "Tidak punya branch sendiri, dan commit-nya sudah ada di versi utama. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau sudah tidak dibutuhkan.")
                    : tr("The main version already has its commits, but some files here may exist only in this folder. Copy what you need first.",
                         "Commit-nya sudah ada di versi utama, tapi bisa jadi ada file yang cuma ada di folder ini. Salin dulu yang kamu butuhkan.")
            }
            if case .branch(let name) = holder {
                return tr("It has no branch of its own. Its commits are also on \(name), and that branch stays if you delete this folder.",
                          "Tidak punya branch sendiri. Commit-nya juga ada di \(name), dan branch itu tetap ada kalau folder ini kamu hapus.")
            }
            return tr("No branch holds its commits. If you delete it, they can be lost. Make a branch from it first if you want to keep them.",
                      "Tidak ada branch yang menyimpan commit-nya. Kalau dihapus, commit itu bisa hilang. Buat branch dulu dari sini kalau mau disimpan.")
        }
        return tr("Its commits are not in the main version yet, so Prune does not tick it for you. If you delete it, the branch stays.", "Isinya belum masuk ke versi utama, jadi Prune tidak mencentangnya sendiri. Kalau kamu hapus, branch-nya tetap ada.")
    }
}
