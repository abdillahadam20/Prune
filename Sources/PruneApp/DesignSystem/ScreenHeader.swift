import SwiftUI

struct ScreenHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 32, weight: .bold)).foregroundStyle(Theme.ink)
            Text(subtitle).font(.system(size: 15)).foregroundStyle(Theme.dim)
        }
        .padding(.horizontal, 56)
        .padding(.top, 48)
    }
}
