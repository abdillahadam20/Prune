import PruneCore
import SwiftUI

/// Turns the GitHub check on and off, and says what is missing when it does not work.
struct PullRequestSwitch: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if state.isLoadingPullRequests { ProgressView().controlSize(.mini) }
            Text(message).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            Button { Task { await state.setShowsPullRequests(!state.showsPullRequests) } } label: {
                Text(state.showsPullRequests ? tr("Turn off", "Matikan") : tr("Show pull requests", "Tampilkan pull request"))
                    .fontWeight(.semibold).foregroundStyle(Theme.brand).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .fixedSize()
            .disabled(state.isLoadingPullRequests || state.isRunningPlan)
        }
        .font(.system(size: 13))
    }

    private var message: String {
        guard state.showsPullRequests else {
            return tr("GitHub knows about merges that git cannot see. This uses the internet.", "GitHub tahu PR yang sudah digabung tapi tidak terlihat oleh git. Ini memakai internet.")
        }
        if state.isLoadingPullRequests { return tr("Asking GitHub…", "Bertanya ke GitHub…") }
        return switch state.pullRequestProblem {
        case nil: tr("Pull requests come from GitHub.", "Pull request diambil dari GitHub.")
        case .notInstalled: tr("GitHub's gh tool is not installed. Get it at cli.github.com, then scan again.", "Alat gh dari GitHub belum terpasang. Ambil di cli.github.com, lalu pindai ulang.")
        case .notSignedIn: tr("You are not signed in. Run gh auth login in your terminal, then scan again.", "Kamu belum login. Jalankan gh auth login di terminal, lalu pindai ulang.")
        case .unreadable(let repos): tr("GitHub gave no answer for ", "Tidak ada jawaban dari GitHub untuk ") + repos.joined(separator: ", ")
            + tr(". Check your connection and that your account can open it.", ". Cek internet, dan apakah akunmu punya akses.")
        }
    }
}
