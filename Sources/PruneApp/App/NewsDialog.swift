import PruneCore
import SwiftUI

/// What changed in every version. The texts come with the app, so nothing is downloaded.
struct NewsDialog: View {
    @Environment(AppState.self) private var state

    var body: some View {
        AskDialog(symbol: "sparkles", title: tr("What's new", "Yang baru"), action: tr("Close", "Tutup"), hasCancel: false, onAction: {}) {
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
                            ForEach(notes.lines, id: \.self) { line in
                                HStack(alignment: .firstTextBaseline, spacing: 9) {
                                    Circle().fill(Theme.faint).frame(width: 4, height: 4).offset(y: -3).accessibilityHidden(true)
                                    Text(line).fixedSize(horizontal: false, vertical: true)
                                }
                            }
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
