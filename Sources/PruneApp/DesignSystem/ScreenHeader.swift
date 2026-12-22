import SwiftUI

struct ScreenHeader<Buttons: View>: View {
    @Environment(\.layout) private var layout
    let title: String
    let subtitle: String
    @ViewBuilder var buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 16) {
                Text(title).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                buttons.fixedSize()
            }
            Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.dim)
        }
        .padding(.horizontal, layout.gutter)
        .padding(.top, 62)
    }
}

extension ScreenHeader where Buttons == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}
