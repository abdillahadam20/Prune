import PruneCore
import SwiftUI

/// Turns the GitHub check on and off from the header, so it is found without scrolling to the end.
struct PullRequestButton: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        if state.hasGitHubTasks || state.showsPullRequests {
            Button { Task { await state.setShowsPullRequests(!state.showsPullRequests) } } label: {
                HStack(spacing: 6) {
                    Group {
                        if state.isLoadingPullRequests { ProgressView().controlSize(.small) }
                        else { Image(systemName: "arrow.triangle.pull") }
                    }
                    .frame(width: 16, height: 16)
                    if !layout.isCompact { Text(tr("Pull requests", "Pull request")) }
                }
            }
            .help(state.showsPullRequests
                ? tr("Pull requests are shown. Click to turn off.", "Status pull request ditampilkan. Klik untuk mematikan.")
                : tr("Show pull requests from GitHub. This uses the internet.", "Tampilkan status pull request dari GitHub. Ini memakai internet."))
            .accessibilityLabel(tr("Pull requests", "Pull request"))
            .accessibilityAddTraits(state.showsPullRequests ? .isSelected : AccessibilityTraits())
            .buttonStyle(QuietButtonStyle(isTinted: state.showsPullRequests))
            .disabled(state.isLoadingPullRequests || state.isRunningPlan)
        }
    }
}

/// The first-time offer for the GitHub check, and what went wrong the last time it asked.
struct PullRequestNotice: View {
    @Environment(AppState.self) private var state

    var body: some View {
        if !state.showsPullRequests, !state.declinedPullRequests, state.hasGitHubTasks {
            box(symbol: "arrow.triangle.pull", tint: Theme.accent,
                title: tr("See where your pull requests stand?", "Lihat status pull request kamu?"),
                text: tr("Prune asks GitHub which ones are approved, waiting or merged. This uses the internet and the gh tool you signed in to.",
                         "Prune bertanya ke GitHub mana yang sudah disetujui, menunggu, atau digabung. Ini memakai internet dan alat gh yang sudah kamu login.")) {
                Button(tr("Show", "Tampilkan")) { Task { await state.setShowsPullRequests(true) } }
                    .buttonStyle(QuietButtonStyle(isTinted: true))
                Button(tr("Not now", "Nanti saja")) { state.declinePullRequests() }
                    .buttonStyle(QuietButtonStyle())
            }
        } else if state.showsPullRequests, !state.isLoadingPullRequests, let problem = state.pullRequestProblem {
            switch problem {
            case .notInstalled:
                SignInGuide(title: tr("Prune needs GitHub's gh tool for this", "Prune perlu alat gh dari GitHub untuk ini"),
                            steps: SignInGuide.steps(forPullRequests: true), onRetry: { Task { await state.setShowsPullRequests(true) } })
            case .notSignedIn:
                SignInGuide(title: tr("You are not signed in to GitHub", "Kamu belum login ke GitHub"),
                            steps: SignInGuide.steps(forPullRequests: true),
                            onRetry: { Task { await state.setShowsPullRequests(true) } })
            case .unreadable(let repos):
                box(symbol: "exclamationmark.triangle", tint: Theme.amber, text: message(repos)) {
                    Button(tr("Try again", "Coba lagi")) { Task { await state.setShowsPullRequests(true) } }
                        .buttonStyle(QuietButtonStyle(isTinted: true))
                }
            }
        }
    }

    private func box<Buttons: View>(symbol: String, tint: Color, title: String? = nil, text: String,
                                    @ViewBuilder buttons: () -> Buttons) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 12) {
                words(title, text)
                HStack(spacing: 8) { buttons() }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 10))
    }

    private func words(_ title: String?, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            if let title { Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink) }
            Text(text).font(.system(size: 13)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func message(_ repos: [String]) -> String {
        tr("GitHub gave no answer for ", "Tidak ada jawaban dari GitHub untuk ") + repos.joined(separator: ", ")
            + tr(". Check your connection and that your account can open it.", ". Cek internet, dan apakah akunmu punya akses.")
    }
}
