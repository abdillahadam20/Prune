import SwiftUI

struct PlanPanel: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rencana").font(.system(size: 14)).foregroundStyle(Theme.dim)
            Text("0 GB").font(.system(size: 44, weight: .bold)).foregroundStyle(Theme.ink)
            Spacer()
            Button("Jalankan rencana") {}
                .buttonStyle(.borderedProminent)
                .tint(Theme.brand)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
                .disabled(true)
        }
        .padding(32)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.rail)
    }
}
