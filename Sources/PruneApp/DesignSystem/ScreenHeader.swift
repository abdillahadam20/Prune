import SwiftUI

struct ScreenHeader: View {
    @Environment(\.layout) private var layout
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
            Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.dim)
        }
        .padding(.horizontal, layout.gutter)
        .padding(.top, 62)
    }
}
