import PruneCore
import SwiftUI

/// The project's branch menu: its open folders, the branches this folder can move to, and a new branch.
struct BranchMenu: View {
    @Environment(AppState.self) private var state
    @State private var pending: Branch?
    @State private var isConfirming = false
    @State private var isCreating = false
    @State private var newName = ""

    private var git: GitState { state.git }

    private var folders: [WorkItem] {
        (state.work?.items ?? []).filter { $0.repo == state.git.repo && $0.state != .missing }.sorted { $0.worktree.isMain && !$1.worktree.isMain }
    }

    /// A branch open in another folder cannot be taken twice, so it is left out.
    private var offers: [Branch] { git.branches.filter { $0.folder == nil } }

    /// Nothing may change the folder while git is busy, before it is read, or in the middle of a merge.
    private var isBlocked: Bool { git.running != nil || git.copy == nil || git.copy?.isUnfinished == true }

    var body: some View {
        Menu {
            SwiftUI.Section(header: Text(tr("Open folders", "Folder yang terbuka"))) {
                ForEach(folders, id: \.worktree.path) { item in
                    Button((item.worktree.branch ?? tr("no branch", "tanpa branch")) + (item.worktree.isMain ? tr(" (project folder)", " (folder proyek)") : "")) {
                        state.git.open(repo: item.repo, folder: URL(fileURLWithPath: item.worktree.path))
                    }
                }
            }
            if !offers.isEmpty {
                SwiftUI.Section(header: Text(tr("Switch this folder to", "Pindahkan folder ini ke"))) {
                    ForEach(offers.prefix(12), id: \.name) { branch in
                        Button(title(of: branch)) { pick(branch) }
                    }
                    if offers.count > 12 {
                        Menu(tr("More branches", "Branch lainnya")) {
                            ForEach(offers.dropFirst(12).prefix(100), id: \.name) { branch in
                                Button(title(of: branch)) { pick(branch) }
                            }
                        }
                    }
                }
                .disabled(isBlocked)
            }
            Divider()
            Button(tr("New branch…", "Branch baru…")) {
                newName = ""
                isCreating = true
            }
            .disabled(isBlocked)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.branch").font(.system(size: 12, weight: .semibold))
                Text(branch).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 14.5)).foregroundStyle(Theme.dim).contentShape(Rectangle())
        }
        .help(tr("Choose a task of this project", "Pilih pekerjaan lain di proyek ini"))
        .confirmationDialog(question, isPresented: $isConfirming) {
            Button(tr("Switch", "Pindah")) {
                guard let branch = pending else { return }
                pending = nil
                Task { await git.switchTo(branch); await state.scanWork() }
            }
            Button(tr("Cancel", "Batal"), role: .cancel) { pending = nil }
        } message: {
            Text(tr("The files in this folder change under it.", "File di folder ini akan berubah saat sedang dipakai."))
        }
        .alert(tr("New branch", "Branch baru"), isPresented: $isCreating) {
            TextField(tr("For example: fix the total", "Contoh: perbaiki total"), text: $newName)
            Button(tr("Create", "Buat")) {
                let text = newName
                newName = ""
                Task { await git.create(text); await state.scanWork() }
            }
            Button(tr("Cancel", "Batal"), role: .cancel) { newName = "" }
        } message: {
            Text(tr("It starts from \(from). Uncommitted changes come along.", "Dimulai dari \(from). Perubahan yang belum di-commit ikut terbawa."))
        }
    }

    /// A branch that only lives on the server is worth saying so, because a push makes it there.
    private func title(of branch: Branch) -> String {
        branch.remote == nil ? branch.name : branch.name + tr(" (on the server)", " (di server)")
    }

    private func pick(_ branch: Branch) {
        // A branch changes nothing by itself, unless a program keeps writing in the folder meanwhile.
        guard workingProgram != nil else {
            Task { await git.switchTo(branch); await state.scanWork() }
            return
        }
        pending = branch
        isConfirming = true
    }

    private var question: String {
        let name = workingProgram.map(ProgramName.friendly) ?? ""
        return tr("Switch to \(pending?.name ?? "") while \(name) is working here?", "Pindah ke \(pending?.name ?? "") saat \(name) sedang bekerja di sini?")
    }

    /// A new branch starts where the folder is now.
    private var from: String { git.copy?.branch ?? tr("the current commit", "commit yang sekarang") }

    private var workingProgram: String? {
        state.work?.items.first { $0.worktree.path == git.folder?.path }?.runningProgram
    }

    private var branch: String {
        guard let copy = state.git.copy else {
            return folders.first { $0.worktree.path == state.git.folder?.path }?.worktree.branch ?? "…"
        }
        return copy.branch ?? tr("Not on any branch", "Tidak di branch mana pun")
    }
}
