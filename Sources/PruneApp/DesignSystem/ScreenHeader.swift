import SwiftUI

struct ScreenHeader<Buttons: View>: View {
    @Environment(\.layout) private var layout
    let title: String
    let subtitle: String
    @ViewBuilder var buttons: Buttons

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    titleText
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    subtitleText
                        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                }
                Spacer(minLength: 12)
                buttons.fixedSize()
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 16) {
                    Text(title).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    buttons.fixedSize()
                }
                subtitleText
            }
        }
        .padding(.horizontal, layout.gutter)
        .padding(.top, 30)
    }

    private var titleText: some View {
        Text(title).font(.system(size: layout.titleSize, weight: .bold)).foregroundStyle(Theme.ink)
    }

    private var subtitleText: some View {
        Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.dim)
    }
}

extension ScreenHeader where Buttons == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}
