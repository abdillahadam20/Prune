import PruneCore
import SwiftUI

/// The project's branch menu: its open folders, the branches this folder can move to, and a new branch.
struct BranchMenu: View {
    @Environment(AppState.self) private var state
    @State private var pending: Branch?
    @State private var isConfirming = false
    @State private var isCreating = false
    @State private var newName = ""
    @State private var isPicking = false
    /// Held until the panel has closed, because macOS drops a dialog shown while a popover is closing.
    @State private var choice: Choice?

    private var git: GitState { state.git }

    /// What the panel reported, done once it is out of the way.
    private enum Choice {
        case open(WorkItem)
        case switchTo(Branch)
        case create(String)
        case name
    }

    var body: some View {
        Button { isPicking = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.branch").font(.system(size: 12, weight: .semibold))
                Text(branch).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
            }
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(tint)
            .padding(.horizontal, 12).frame(height: 32)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(tr("Switch branch or folder", "Ganti branch atau folder"))
        .accessibilityLabel(tr("Branch: \(branch)", "Branch: \(branch)"))
        .popover(isPresented: $isPicking, arrowEdge: .bottom) {
            BranchPicker { item in
                choice = .open(item)
                isPicking = false
            } onSwitch: { branch in
                choice = .switchTo(branch)
                isPicking = false
            } onCreate: { text in
                choice = .create(text)
                isPicking = false
            } onName: {
                choice = .name
                isPicking = false
            }
        }
        .onChange(of: isPicking) { _, picking in
            guard !picking else { return }
            Task { @MainActor in act() }
        }
        .sheet(isPresented: $isConfirming) {
            AskDialog(symbol: "arrow.triangle.branch", title: question, action: tr("Switch", "Pindah")) {
                guard let branch = pending else { return }
                Task { await git.switchTo(branch); await state.scanWork() }
            } content: {
                Text(tr("The files in this folder change under it.", "File di folder ini akan berubah saat sedang dipakai."))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(isPresented: $isCreating) {
            AskDialog(symbol: "plus", title: tr("New branch", "Branch baru"), action: tr("Create", "Buat"),
                      isReady: !newName.trimmingCharacters(in: .whitespaces).isEmpty) {
                let text = newName
                Task { await git.create(text); await state.scanWork() }
            } content: {
                VStack(alignment: .leading, spacing: 14) {
                    Text(tr("It starts from \(state.branchFrom). Uncommitted changes come along.", "Dimulai dari \(state.branchFrom). Perubahan yang belum di-commit ikut terbawa."))
                        .fixedSize(horizontal: false, vertical: true)
                    TextField(tr("For example: fix the total", "Contoh: perbaiki total"), text: $newName)
                        .textFieldStyle(.plain).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12).frame(height: 40)
                        .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.faint) }
                }
            }
        }
    }

    /// The panel has closed, so a dialog can be shown and the choice made.
    private func act() {
        guard let choice else { return }
        self.choice = nil
        switch choice {
        case .open(let item):
            // Opening the folder that is already open only closes the panel.
            guard item.worktree.path != git.folder?.path else { return }
            git.open(repo: item.repo, folder: URL(fileURLWithPath: item.worktree.path))
        case .switchTo(let branch):
            pick(branch)
        case .create(let text):
            Task { await git.create(text); await state.scanWork() }
        case .name:
            newName = ""
            isCreating = true
        }
    }

    private func pick(_ branch: Branch) {
        // Switching replaces files, which a program at work here may not expect.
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

    private var workingProgram: String? {
        state.work?.items.first { $0.worktree.path == git.folder?.path }?.runningProgram
    }

    /// The same colour the branch has in the history.
    private var tint: Color {
        guard let copy = git.copy, let branch = copy.branch else { return Theme.dim }
        return branch == copy.mainBranch ? Theme.accent : Theme.blue
    }

    private var branch: String {
        guard let copy = state.git.copy else {
            return state.branchFolders.first { $0.worktree.path == state.git.folder?.path }?.worktree.branch ?? "…"
        }
        return copy.branch ?? tr("Not on any branch", "Tidak di branch mana pun")
    }
}
