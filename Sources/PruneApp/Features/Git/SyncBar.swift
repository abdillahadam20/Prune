import PruneCore
import SwiftUI

/// How the folder compares with the server. The cards above do the steps.
struct SyncBar: View {
    @Environment(AppState.self) private var state

    private var git: GitState { state.git }

    var body: some View {
        if let copy = git.copy {
            Text(SyncBar.status(copy, running: git.running))
                .font(.system(size: 13))
                .foregroundStyle(Theme.dim)
                .multilineTextAlignment(.trailing)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

extension SyncBar {
    static func question(_ copy: WorkingCopy) -> String {
        let commits = counted(copy.ahead, "commit", "commit")
        return tr("Push \(commits) to \(copy.remote ?? "")/\(copy.branch ?? "")?", "Push \(commits) ke \(copy.remote ?? "")/\(copy.branch ?? "")?")
    }

    static func explanation(_ copy: WorkingCopy) -> String {
        copy.branch == copy.mainBranch
            ? tr("This is the main branch. Everyone who works on the project gets these commits.", "Ini branch utama. Semua orang di proyek ini akan menerima commit ini.")
            : tr("Others who can open the project will see these commits.", "Orang lain yang bisa membuka proyek ini akan melihat commit ini.")
    }

    static func status(_ copy: WorkingCopy, running: GitState.Task?) -> String {
        switch running {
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

/// The page the pull request card opens.
enum RequestLink: Equatable {
    /// A pull request that already exists on the server.
    case known(PullRequest)
    /// The filled-in form for a new pull request.
    case form(URL)

    var url: URL {
        switch self {
        case .known(let pull): pull.url
        case .form(let page): page
        }
    }
}

extension AppState {
    /// The open or draft pull request of the open folder, if one is known.
    var knownPullRequest: PullRequest? {
        guard let folder = git.folder else { return nil }
        let known = openWork.first { $0.worktree.path == folder.path }?.pullRequest
        guard let known, known.state == .open || known.state == .draft else { return nil }
        return known
    }

    /// What the pull request card can open now, or nil when there is nothing to open.
    var requestLink: RequestLink? {
        guard let copy = git.copy, copy.remote != nil, copy.branch != nil, copy.ahead <= 0,
              let page = copy.requestPage, copy.isPublished else { return nil }
        if let known = knownPullRequest { return .known(known) }
        return .form(page)
    }
}
