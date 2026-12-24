import AppKit
import PruneCore
import SwiftUI

/// The row of things to do with this folder. Two switch the view below; the rest act right away.
struct GitCards: View {
    @Environment(AppState.self) private var state

    private var git: GitState { state.git }

    private enum Card: Hashable {
        case changes, history, update, push, request
    }

    var body: some View {
        ToolCards(cards: cards, selection: selection)
            .sheet(isPresented: Bindable(git).isConfirmingPush) {
                if let copy = git.copy {
                    AskDialog(symbol: "arrow.up", title: SyncBar.question(copy), action: "Push") {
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
            case .push: git.isConfirmingPush = true
            case .request: if let link = state.requestLink { NSWorkspace.shared.open(link.url) }
            }
        }
    }

    private var cards: [ToolCard<Card>] {
        let copy = git.copy
        let hasRemote = copy?.remote != nil && copy?.branch != nil
        let running = git.running != nil
        let main = copy?.mainBranch ?? "main"
        let known = state.knownPullRequest
        return [
            ToolCard(id: Card.changes, symbol: "smallcircle.filled.circle",
                     title: "Commit", note: tr("save the changed files", "simpan file yang berubah"),
                     value: copy.map { "\($0.files.count)" }, isEnabled: !running),
            ToolCard(id: Card.history, symbol: "clock.arrow.circlepath",
                     title: "History", note: tr("every commit so far", "semua commit"),
                     isEnabled: !running),
            ToolCard(id: Card.update, symbol: "arrow.down",
                     title: "Pull", note: tr("get what is new", "ambil yang baru dari server"),
                     value: copy.flatMap { $0.behind > 0 ? "\($0.behind)" : nil },
                     isEnabled: !running && hasRemote),
            ToolCard(id: Card.push, symbol: "arrow.up",
                     title: "Push", note: tr("send commits to the server", "kirim commit ke server"),
                     value: copy.flatMap { $0.ahead > 0 ? "\($0.ahead)" : nil },
                     isEnabled: !running && hasRemote && (copy?.ahead ?? 0) > 0),
            ToolCard(id: Card.request, symbol: "arrow.triangle.pull",
                     title: "Pull request",
                     note: known.map { "PR #\($0.number)" } ?? tr("ask to join \(main)", "minta digabung ke \(main)"),
                     isEnabled: !running && state.requestLink != nil),
        ]
    }
}
