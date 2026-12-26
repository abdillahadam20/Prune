import PruneCore
import SwiftUI

/// Prune's own question before something happens. Shown with `.sheet`, so macOS keeps the window behind it still.
struct AskDialog<Content: View>: View {
    @Environment(\.dismiss) private var dismiss
    /// Nil shows Prune's own logo, for news from Prune itself.
    let symbol: String?
    let title: String
    let action: String
    var cancel = tr("Cancel", "Batal")
    /// Red, and Return does not press it: deleting takes a click.
    var isDestructive = false
    var isReady = true
    var hasCancel = true
    /// For an action that takes a moment and can fail: the caller shows how it went.
    var staysOpen = false
    let onAction: () -> Void
    @ViewBuilder let content: Content

    private var tone: Color { isDestructive ? Theme.red : Theme.accent }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if let symbol { Image(systemName: symbol).font(.system(size: 19, weight: .medium)).foregroundStyle(tone) } else { PruneMark().frame(height: 26) }
            }
                .frame(width: 44, height: 44)
                .background(tone.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 21, weight: .bold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 16)
                .accessibilityAddTraits(.isHeader)
            content
                .font(.system(size: 13.5)).foregroundStyle(Theme.dim)
                .padding(.top, 8)
            HStack(spacing: 10) {
                if hasCancel {
                    button(cancel, ink: Theme.ink, fill: Theme.selected) { dismiss() }
                        .keyboardShortcut(.cancelAction)
                }
                button(action, ink: .white, fill: isDestructive ? Theme.danger : Theme.brand) {
                    if !staysOpen { dismiss() }
                    onAction()
                }
                .keyboardShortcut(isDestructive ? nil : .defaultAction)
                .disabled(!isReady)
                .opacity(isReady ? 1 : 0.45)
            }
            .padding(.top, 24)
        }
        .padding(26)
        .frame(width: 400)
        .background(Theme.solid)
        .presentationBackground(Theme.solid)
    }

    private func button(_ title: String, ink: Color, fill: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity).frame(height: 42)
                .background(fill, in: RoundedRectangle(cornerRadius: 10))
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}
