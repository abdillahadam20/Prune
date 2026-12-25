import PruneCore
import SwiftUI

/// Asks once whether the user wants to try the glass look, and then whether to keep it. Never in the way of the screen.
struct GlassOffer: View {
    enum Step: String { case ask, trying, done }

    @Environment(AppState.self) private var state

    var body: some View {
        let isTrying = state.glassOffer == .trying
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "sparkles.rectangle.stack").font(.system(size: 17)).foregroundStyle(Theme.accent)
                Text(isTrying ? tr("Do you like the glass look?", "Suka tampilan kaca ini?") : tr("New: a glass look", "Ada tampilan baru: kaca"))
                    .font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
            }
            Text(isTrying ? tr("Go back whenever you like: it is a switch in the settings, the gear at the top right.",
                               "Kamu bisa ganti kapan saja lewat pengaturan, ikon gerigi di kanan atas.")
                : tr("Your desktop shines softly through the window. With a busy wallpaper, words can be a little harder to read.",
                     "Wallpaper kamu tembus samar di belakang jendela. Kalau wallpapernya ramai, tulisan bisa sedikit lebih susah dibaca."))
                .font(.system(size: 13)).lineSpacing(3).foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(isTrying ? tr("Go back", "Kembali seperti semula") : tr("No, thanks", "Tidak, makasih")) { state.answerGlass(false) }
                    .buttonStyle(QuietButtonStyle())
                Button { state.answerGlass(true) } label: {
                    Text(isTrying ? tr("Keep it", "Pakai terus") : tr("Try it", "Coba"))
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(height: 32)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
            }
            .padding(.top, 16)
        }
        .padding(20)
        .frame(width: 360)
        .background { RoundedRectangle(cornerRadius: 16).fill(Theme.solid).shadow(color: .black.opacity(0.22), radius: 24, y: 8) }
        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.line) }
        .padding(24)
    }
}
