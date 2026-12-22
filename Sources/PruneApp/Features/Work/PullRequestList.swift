import AppKit
import PruneCore
import SwiftUI

/// The user's own pull requests, at the top of the Work screen while GitHub is asked.
struct PullRequestList: View {
    @Environment(AppState.self) private var state
    @State private var showsAllMerged = false

    /// Merged ones are only a reminder, so a busy week must not push the open tasks off the screen.
    private static let mergedShown = 3

    var body: some View {
        if state.showsPullRequests {
            if let requests = state.ownPullRequests {
                list(requests)
            } else if state.isLoadingPullRequests {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(tr("Asking GitHub…", "Bertanya ke GitHub…")).foregroundStyle(Theme.dim)
                }
            }
        }
    }

    private func list(_ requests: [OwnPullRequest]) -> some View {
        let open = requests.filter { $0.stage != .merged }.count
        return VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Your pull requests", "Pull request kamu"), remark: "\(open) " + tr("open", "terbuka"))
            // A failed account may be hiding some, so the sentence is only said when every one answered.
            if open == 0, state.pullRequestProblem == nil {
                Text(tr("You have no open pull requests.", "Kamu tidak punya pull request yang terbuka."))
                    .font(.system(size: 14))
                    .foregroundStyle(Theme.dim)
                    .padding(.vertical, 12)
            }
            let merged = requests.filter { $0.stage == .merged }
            let hidden = showsAllMerged ? 0 : max(0, merged.count - Self.mergedShown)
            ForEach(ordered(requests).dropLast(hidden)) { request in
                row(request)
            }
            if hidden > 0 {
                Button { showsAllMerged = true } label: {
                    Text(tr("Show \(hidden) more merged", "Tampilkan \(hidden) lagi yang sudah digabung"))
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.brand)
                        .padding(.vertical, 12).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
            }
        }
    }

    private func row(_ request: OwnPullRequest) -> some View {
        Button { NSWorkspace.shared.open(request.url) } label: {
            TaskRow(symbol: symbol(request.stage), tint: tint(request.stage), title: request.title,
                    subtitle: "\(request.project) #\(request.number), " + ago(request.date),
                    shortSubtitle: "#\(request.number), " + ago(request.date),
                    reasonSymbol: symbol(request.stage), reason: reason(request), size: nil)
        }
        .buttonStyle(RowStyle())
        .help(tr("Open on GitHub", "Buka di GitHub"))
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
    }

    /// In the order of the stages, newest first inside each.
    private func ordered(_ requests: [OwnPullRequest]) -> [OwnPullRequest] {
        OwnPullRequest.Stage.allCases.flatMap { stage in requests.filter { $0.stage == stage } }
    }

    private func reason(_ request: OwnPullRequest) -> String {
        // A trouble says more than the stage alone.
        switch request.trouble {
        case .conflict: return tr("Conflicts with the main version", "Bentrok dengan versi utama")
        case .failedChecks: return tr("Checks failed", "Gagal di pemeriksaan otomatis")
        case .changesRequested: return tr("Changes requested", "Minta diperbaiki")
        case .checksRunning: return tr("Approved, checks still running", "Disetujui, pemeriksaan masih berjalan")
        case nil: break
        }
        switch request.stage {
        case .needsYou: return tr("Needs a look", "Perlu dicek dulu")
        case .ready: return tr("Approved, ready to merge", "Disetujui, siap digabung")
        case .waiting: return tr("Waiting for review", "Menunggu review")
        case .draft: return tr("Draft", "Draf")
        case .merged: return tr("Merged", "Sudah digabung")
        }
    }

    private func symbol(_ stage: OwnPullRequest.Stage) -> String {
        switch stage {
        case .needsYou: "exclamationmark.triangle"
        case .ready, .merged: "checkmark"
        case .waiting: "clock"
        case .draft: "pencil"
        }
    }

    private func tint(_ stage: OwnPullRequest.Stage) -> Color {
        switch stage {
        case .needsYou: Theme.amber
        case .ready, .merged: Theme.green
        case .waiting: Theme.blue
        case .draft: Theme.dim
        }
    }
}
