import AppKit
import PruneCore
import SwiftUI

/// The row of things to do with this folder. Two switch the view below; the rest act right away.
struct GitCards: View {
    @Environment(AppState.self) private var state
    @State private var isConfirmingPush = false

    private var git: GitState { state.git }

    private enum Card: Hashable {
        case changes, history, update, push, request
    }

    var body: some View {
        ToolCards(cards: cards, selection: selection)
            .sheet(isPresented: $isConfirmingPush) {
                if let copy = git.copy {
                    AskDialog(symbol: "arrow.up", title: SyncBar.question(copy), action: tr("Push", "Push")) {
                        Task { await git.push(); await state.scanWork() }
                    } content: {
                        Text(SyncBar.explanation(copy)).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
    }

    private var selection: Binding<Card> {
        Binding {
            git.tab == .history ? .history : .changes
        } set: { card in
            switch card {
            case .changes: git.tab = .changes
            case .history: git.tab = .history
            case .update: Task { await git.update() }
            case .push: isConfirmingPush = true
            case .request: if let link = state.requestLink { NSWorkspace.shared.open(link.url) }
            }
        }
    }

    private var cards: [ToolCard<Card>] {
        let copy = git.copy
        let hasRemote = copy?.remote != nil && copy?.branch != nil
        let running = git.running != nil
        let known = state.knownPullRequest
        return [
            ToolCard(id: Card.changes, symbol: "smallcircle.filled.circle",
                     title: tr("Commit", "Commit"), note: tr("changed files", "file berubah"),
                     value: copy.map { "\($0.files.count)" }, isEnabled: !running),
            ToolCard(id: Card.history, symbol: "clock.arrow.circlepath",
                     title: tr("History", "Riwayat"), note: tr("all branches", "semua branch"),
                     isEnabled: !running),
            ToolCard(id: Card.update, symbol: "arrow.down",
                     title: tr("Get updates", "Perbarui"), note: tr("from the server", "dari server"),
                     value: copy.flatMap { $0.behind > 0 ? "\($0.behind)" : nil },
                     isEnabled: !running && hasRemote),
            ToolCard(id: Card.push, symbol: "arrow.up",
                     title: tr("Push", "Push"), note: tr("commits to send", "commit siap dikirim"),
                     value: copy.map { "\($0.ahead)" },
                     isEnabled: !running && hasRemote && (copy?.ahead ?? 0) > 0),
            ToolCard(id: Card.request, symbol: "arrow.triangle.pull",
                     title: tr("Pull request", "Pull request"),
                     note: known.map { "PR #\($0.number)" } ?? tr("opens your browser", "dibuka di browser"),
                     isEnabled: !running && state.requestLink != nil),
        ]
    }
}
