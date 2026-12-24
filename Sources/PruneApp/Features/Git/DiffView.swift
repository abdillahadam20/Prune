import PruneCore
import SwiftUI

/// Added and removed lines of one file.
struct DiffView: View {
    let emptyNote: String
    /// Nil when there is too much to draw.
    let read: @Sendable () -> [DiffLine]?
    @State private var lines: [DiffLine]?
    @State private var isTooBig = false
    /// More lines than this wait for a click.
    var atFirst = 400
    private let most = 400
    @State private var isWhole = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if isTooBig {
                note(tr("Too many changes to show here.", "Perubahannya terlalu banyak untuk ditampilkan di sini."))
            } else if let lines {
                if lines.isEmpty {
                    note(emptyNote)
                }
                let shown = isWhole ? most : atFirst
                ForEach(Array(lines.prefix(shown).enumerated()), id: \.offset) { _, line in row(line) }
                if lines.count > shown, shown < most {
                    Button(tr("Show the rest", "Tampilkan sisanya")) { isWhole = true }
                        .buttonStyle(RowStyle()).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.accent).padding(12)
                } else if lines.count > shown {
                    note(tr("and \(lines.count - shown) more lines", "dan \(lines.count - shown) baris lagi"))
                }
            } else {
                ProgressView().controlSize(.small).padding(12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
        .task {
            let read = read
            let result = await Task.detached(priority: .userInitiated) { read() }.value
            isTooBig = result == nil
            lines = result
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(.system(size: 12.5)).foregroundStyle(Theme.dim).padding(12)
    }

    @ViewBuilder private func row(_ line: DiffLine) -> some View {
        if line.kind == .gap {
            Text("⋯").font(.system(size: 12)).foregroundStyle(Theme.dim).frame(maxWidth: .infinity).background(Theme.rail)
        } else {
            let tint: Color? = line.kind == .added ? Theme.green : line.kind == .removed ? Theme.red : nil
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(line.kind == .added ? "+" : line.kind == .removed ? "−" : " ").foregroundStyle(tint ?? Theme.dim)
                Text(line.text.isEmpty ? " " : line.text).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
            }
            .font(.system(size: 11.5, design: .monospaced))
            .padding(.horizontal, 10).padding(.vertical, 1.5)
            .background(tint?.opacity(0.1) ?? .clear)
        }
    }
}
