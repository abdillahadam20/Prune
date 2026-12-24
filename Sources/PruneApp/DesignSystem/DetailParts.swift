import PruneCore
import SwiftUI

/// The pieces a detail page is made of.
struct BackLink: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 14))
            }
            .foregroundStyle(Theme.dim).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .keyboardShortcut(.cancelAction)
    }
}

struct DetailHeader: View {
    @Environment(\.layout) private var layout
    let pill: String
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let statement: String
    let advice: String

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label(pill, systemImage: symbol)
                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(tint)
                .padding(.horizontal, 12).frame(height: 28)
                .background(tint.opacity(0.13), in: Capsule())
            Text(title).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink).padding(.top, 14)
            Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.dim).padding(.top, 5)
            Text(statement).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink).padding(.top, 28)
            Text(advice).font(.system(size: 14.5)).lineSpacing(3).foregroundStyle(Theme.dim).padding(.top, 6)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct FactGrid<Facts: View>: View {
    @Environment(\.layout) private var layout
    @ViewBuilder let facts: Facts

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20, alignment: .topLeading), count: layout.isCompact ? 2 : 3),
                  alignment: .leading, spacing: 22) { facts }
    }
}

struct Fact: View {
    let symbol: String
    let label: String
    let value: String

    init(_ symbol: String, _ label: String, _ value: String) {
        (self.symbol, self.label, self.value) = (symbol, label, value)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(label, systemImage: symbol).font(.system(size: 13)).foregroundStyle(Theme.dim)
            Text(value).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ActionButton: View {
    let title: String
    let symbol: String
    var prominent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 12, weight: .semibold))
                Text(title).font(.system(size: 13.5, weight: .medium)).lineLimit(1).fixedSize()
            }
            .foregroundStyle(prominent ? .white : Theme.ink)
            .padding(.horizontal, 14).frame(height: 38)
            .background(prominent ? Theme.brand : Theme.surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay { if !prominent { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.line) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}

/// Selectable lines with a note at the right, cut off after 30.
struct DetailList: View {
    struct Line { var text: String; var note: String? }

    let title: String
    let lines: [Line]
    private let shown = 30

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: "\(lines.count)")
            ForEach(Array(lines.prefix(shown).enumerated()), id: \.offset) { _, line in
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(line.text).foregroundStyle(Theme.ink).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if let note = line.note { Text(note).font(.system(size: 12.5)).foregroundStyle(Theme.dim).fixedSize() }
                }
                .font(.system(size: 13.5))
                .padding(.vertical, 9)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            if lines.count > shown {
                Text(tr("and \(lines.count - shown) more", "dan \(lines.count - shown) lagi"))
                    .font(.system(size: 13)).foregroundStyle(Theme.dim).padding(.top, 10)
            }
        }
    }
}
