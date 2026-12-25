import SwiftUI

/// Title of a list, a short remark at the right, and the dark rule under both.
struct GroupHeader: View {
    let title: String
    var remark: String?
    /// What the group is, for someone who sees it for the first time.
    var note: String?

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                if let remark { Text(remark).font(.system(size: 13)).foregroundStyle(Theme.dim) }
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
