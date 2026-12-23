import AppKit
import PruneCore
import SwiftUI

/// A page on the website that says where feedback goes. Prune itself sends nothing: it only opens the browser,
/// with its version in the address so nobody has to look it up.
enum Feedback {
    @MainActor static func open(language: Language, version: String?) {
        var page = URLComponents(string: "https://getprune.web.id" + (language == .indonesian ? "/id/feedback" : "/feedback"))!
        page.queryItems = [URLQueryItem(name: "system", value: "Mac")] + (version.map { [URLQueryItem(name: "version", value: $0)] } ?? [])
        NSWorkspace.shared.open(page.url!)
    }
}

struct FeedbackRow: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Button { Feedback.open(language: state.language, version: state.updates.version) } label: {
            HStack(spacing: 7) {
                Image(systemName: "bubble.left").font(.system(size: 12, weight: .medium)).frame(width: 14)
                Text(tr("Send feedback", "Kirim masukan"))
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.dim)
            }
            .font(.system(size: 12.5)).foregroundStyle(Theme.ink)
            .frame(height: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(tr("Opens a page in your browser. Prune sends nothing by itself.", "Membuka halaman di browser. Prune sendiri tidak mengirim apa pun."))
    }
}
