import AppKit
import PruneCore
import SwiftUI

/// How the folder compares with the server, and the next step: update, push or open a pull request.
struct SyncBar: View {
    @Environment(AppState.self) private var state
    @State private var isConfirming = false

    private var git: GitState { state.git }

    var body: some View {
        if let copy = git.copy {
            HStack(spacing: 8) {
                Text(status(copy)).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if copy.remote != nil, copy.branch != nil {
                    Button { Task { await git.update() } } label: {
                        Label(tr("Get updates", "Perbarui"), systemImage: "arrow.down")
                    }
                    .help(tr("Asks the server for new commits", "Mengambil commit baru dari server"))
                    if copy.ahead > 0 {
                        Button { isConfirming = true } label: { Label("Push \(copy.ahead)", systemImage: "arrow.up") }
                            .buttonStyle(QuietButtonStyle(isTinted: true))
                    } else if let page = copy.requestPage, copy.isPublished {
                        requestButton(page)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .buttonStyle(QuietButtonStyle())
            .disabled(git.running != nil)
            .sheet(isPresented: $isConfirming) {
                AskDialog(symbol: "arrow.up", title: question(copy), action: "Push") {
                    Task { await git.push(); await state.scanWork() }
                } content: {
                    Text(copy.branch == copy.mainBranch
                         ? tr("This is the main branch. Everyone who works on the project gets these commits.", "Ini branch utama. Semua orang di proyek ini akan menerima commit ini.")
                         : tr("Others who can open the project will see these commits.", "Orang lain yang bisa membuka proyek ini akan melihat commit ini."))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder private func requestButton(_ page: URL) -> some View {
        let known = state.openWork.first { $0.worktree.path == git.folder?.path }?.pullRequest
        if let known, known.state == .open || known.state == .draft {
            Button { NSWorkspace.shared.open(known.url) } label: { Label("PR #\(known.number)", systemImage: "arrow.up.right") }
        } else {
            Button { NSWorkspace.shared.open(page) } label: { Label(tr("Create PR", "Buat PR"), systemImage: "arrow.up.right") }
                .buttonStyle(QuietButtonStyle(isTinted: true))
                .help(tr("Opens the form in your browser, already filled in", "Membuka formulirnya di browser, sudah terisi"))
        }
    }

    private func question(_ copy: WorkingCopy) -> String {
        let commits = counted(copy.ahead, "commit", "commit")
        return tr("Push \(commits) to \(copy.remote ?? "")/\(copy.branch ?? "")?", "Push \(commits) ke \(copy.remote ?? "")/\(copy.branch ?? "")?")
    }

    private func status(_ copy: WorkingCopy) -> String {
        switch git.running {
        case .commit: return tr("Committing…", "Sedang commit…")
        case .push: return tr("Pushing…", "Sedang push…")
        case .update: return tr("Asking the server…", "Bertanya ke server…")
        case .branch: return tr("Changing the branch…", "Mengganti branch…")
        case nil: break
        }
        if copy.remote == nil { return tr("Only on this Mac, no server is set up.", "Hanya di Mac ini, belum terhubung ke server.") }
        if copy.ahead > 0, copy.behind > 0 { return tr("\(copy.ahead) to push, \(copy.behind) to get", "\(copy.ahead) belum di-push, \(copy.behind) belum diambil") }
        if copy.ahead > 0 { return counted(copy.ahead, "commit", "commit") + tr(" not pushed", " belum di-push") }
        if copy.behind > 0 { return counted(copy.behind, "new commit", "commit baru") + tr(" on the server", " di server") }
        return copy.isPublished ? tr("Everything is pushed", "Semua sudah di-push") : tr("Not on the server yet", "Belum ada di server")
    }
}
