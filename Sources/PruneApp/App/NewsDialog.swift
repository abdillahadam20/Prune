import PruneCore
import SwiftUI

/// What changed in every version. The texts come with the app, so nothing is downloaded.
struct NewsDialog: View {
    @Environment(AppState.self) private var state

    var body: some View {
        AskDialog(symbol: nil, title: tr("What's new", "Yang baru"), action: tr("Close", "Tutup"), hasCancel: false, onAction: {}) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(ReleaseNotes.all) { notes in
                        VStack(alignment: .leading, spacing: 9) {
                            HStack {
                                Text(notes.version).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                                Spacer()
                                if notes.version == state.updates.version {
                                    Text(tr("you have this one", "versi kamu sekarang")).font(.system(size: 12.5))
                                }
                            }
                            Rectangle().fill(Theme.line).frame(height: 1)
                            NewsLines(notes: notes)
                        }
                    }
                }
                .padding(.top, 8)
                .padding(.trailing, 4)
            }
            .frame(height: 420)
        }
    }
}

private struct NewsLines: View {
    let notes: ReleaseNotes

    var body: some View {
        ForEach(notes.lines, id: \.self) { line in
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                Circle().fill(Theme.faint).frame(width: 4, height: 4).offset(y: -3).accessibilityHidden(true)
                Text(line).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// Shown once after an update that brought something new.
struct UpdatedDialog: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let version = state.updates.version ?? ""
        AskDialog(symbol: nil, title: tr("Prune is now \(version)", "Prune sekarang versi \(version)"), action: tr("Close", "Tutup"), hasCancel: false, onAction: {}) {
            VStack(alignment: .leading, spacing: 9) {
                if let notes = ReleaseNotes.all.first(where: { $0.version == version }) {
                    NewsLines(notes: notes)
                    Rectangle().fill(Theme.line).frame(height: 1).padding(.vertical, 7)
                }
                Text(tr("Help Prune keep growing", "Bantu Prune terus berkembang")).fontWeight(.semibold).foregroundStyle(Theme.ink)
                Text(tr("Prune is free, has no ads, and is made by one developer. If it helps you, your support keeps new features and fixes coming.",
                        "Prune gratis, tanpa iklan, dan dibuat oleh satu developer. Kalau Prune membantumu, dukunganmu bikin fitur baru dan perbaikannya terus jalan."))
                    .fixedSize(horizontal: false, vertical: true)
                SupportLinks()
            }
        }
    }
}

struct SupportLinks: View {
    var body: some View {
        HStack(spacing: 8) {
            ForEach(SupportPage.allCases, id: \.self) { page in
                Button { NSWorkspace.shared.open(page.url) } label: { Label(page.rawValue, systemImage: page == .github ? "heart" : "cup.and.saucer").lineLimit(1) }
                    .buttonStyle(QuietButtonStyle())
                    .help(tr("Opens in your browser.", "Terbuka di browser kamu."))
            }
        }
    }
}
