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
                .padding(.top, 30)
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
        VStack(spacing: 0) {
            HStack(spacing: 22) {
                tab(.changes, tr("Changes", "Perubahan"))
                tab(.history, tr("History", "Riwayat"))
                Spacer(minLength: 0)
            }
            Rectangle().fill(Theme.line).frame(height: 1)
        }
    }

    private func tab(_ tab: GitState.Tab, _ title: String) -> some View {
        let selected = git.tab == tab
        let count = tab == .changes ? git.copy?.files.count ?? 0 : 0
        return Button { git.tab = tab } label: {
            HStack(spacing: 6) {
                Text(title).font(.system(size: 14.5, weight: selected ? .semibold : .regular))
                if count > 0 {
                    Text("\(count)").font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 7).padding(.vertical, 1)
                        .background(Theme.rail, in: Capsule())
                }
            }
            .foregroundStyle(selected ? Theme.ink : Theme.dim)
            .frame(height: 34)
            .overlay(alignment: .bottom) {
                if selected { Rectangle().fill(Theme.ink).frame(height: 2) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityLabel(count > 0 ? title + ", " + counted(count, "file", "file") : title)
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

/// The project's name, which opens the picker, and below it the folder and branch.
private struct ProjectMenu: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @State private var isPicking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button { isPicking = true } label: {
                HStack(spacing: 10) {
                    Text(state.git.repo?.lastPathComponent ?? "Git")
                        .font(.system(size: layout.titleSize, weight: .bold)).lineLimit(1).truncationMode(.middle)
                    Image(systemName: "chevron.down").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.dim)
                }
                .foregroundStyle(Theme.ink).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(tr("Choose another project", "Pilih proyek lain"))
            .popover(isPresented: $isPicking, arrowEdge: .bottom) {
                ProjectPicker { repo in
                    isPicking = false
                    // Picking the one already open only closes the picker.
                    guard repo != state.git.repo else { return }
                    state.git.open(repo: repo, folder: repo)
                }
            }
            BranchMenu()
        }
        .pointingHand()
    }
}

private struct NoticeView: View {
    @Environment(AppState.self) private var state
    let notice: GitState.Notice

    var body: some View {
        switch notice {
        case .signIn(let signIn):
            // The Push button is right there, so retrying is the user's own click.
            SignInGuide(title: title(signIn), steps: SignInGuide.steps(service: signIn.service, host: signIn.host,
                                                                      usesSSH: signIn.usesSSH, need: signIn.need),
                        onClose: { state.git.notice = nil })
        case .done(let text):
            line(text, isProblem: false)
        case .problem(let text, let details):
            line(text, details: details, isProblem: true)
        }
    }

    private func title(_ signIn: SignIn) -> String {
        if signIn.need == .trustServer {
            return tr("This Mac does not know \(signIn.host) yet", "Mac ini belum mengenal \(signIn.host)")
        }
        let name = switch signIn.service {
        case .gitHub: "GitHub"
        case .gitLab: "GitLab"
        case .other: signIn.host
        }
        return tr("You are not signed in to \(name)", "Kamu belum login ke \(name)")
    }

    private func line(_ text: String, details: String? = nil, isProblem: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: isProblem ? "exclamationmark.triangle" : "checkmark")
                .foregroundStyle(isProblem ? Theme.amber : Theme.green)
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
            Spacer(minLength: 0)
            Button { state.git.notice = nil } label: { Image(systemName: "xmark").foregroundStyle(Theme.dim).contentShape(Rectangle()) }
                .buttonStyle(RowStyle()).accessibilityLabel(tr("Close", "Tutup"))
        }
        .font(.system(size: 13))
        .padding(12)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 9))
    }
}
