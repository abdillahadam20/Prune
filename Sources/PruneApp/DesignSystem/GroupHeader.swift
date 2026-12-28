import PruneCore
import SwiftUI

/// Title of a list, a short remark at the right, and the dark rule under both.
struct GroupHeader: View {
    let title: String
    var remark: String?
    /// What the group is, for someone who sees it for the first time.
    var note: String?
    /// Shows a button to look again. With a value it turns while that runs.
    var refresh: Refresh?

    struct Refresh {
        var isRunning: Bool
        var action: () -> Void
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                if let remark { Text(remark).font(.system(size: 13)).foregroundStyle(Theme.dim) }
                if let refresh {
                    Button(action: refresh.action) {
                        Group {
                            if refresh.isRunning { ProgressView().controlSize(.mini) } else { Image(systemName: "arrow.clockwise").font(.system(size: 12, weight: .semibold)) }
                        }
                        .foregroundStyle(Theme.ink)
                        .frame(width: 28, height: 26)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 7))
                        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.line) }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(RowStyle())
                    .disabled(refresh.isRunning)
                    .help(tr("Check again", "Cek ulang"))
                    .accessibilityLabel(tr("Check \(title) again", "Cek ulang \(title)"))
                }
            }
            .lineLimit(1)
            Rectangle().fill(Theme.ink.opacity(0.85)).frame(height: 1.5)
            if let note {
                Text(note).font(.system(size: 13)).foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 680, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.bottom, 4)
            }
        }
    }
}
