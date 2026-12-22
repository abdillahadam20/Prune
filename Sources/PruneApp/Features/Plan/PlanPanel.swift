import SwiftUI

struct PlanPanel: View {
    @Environment(\.layout) private var layout

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rencana").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text("0 GB").font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
            Text("Belum ada yang dipilih").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Spacer()
            Button {} label: {
                Text("Jalankan rencana")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.dim)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    // Turns Theme.brand with white text once the plan has something in it.
                    .background(Theme.selected, in: RoundedRectangle(cornerRadius: 10))
            }
            .buttonStyle(.plain)
            .disabled(true)
            Text("Kamu konfirmasi dulu sebelum ada yang dihapus.")
                .font(.system(size: 12)).foregroundStyle(Theme.dim)
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
        }
        .padding(.horizontal, layout.planPadding)
        .padding(.top, 60)
        .padding(.bottom, 32)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.paper)
    }
}
