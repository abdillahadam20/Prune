import PruneCore
import SwiftUI

/// Shown until the user says where Prune may look. Nothing is scanned before that.
struct OnboardingView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        HStack(spacing: 0) {
            promise
                .padding(.leading, layout.isCompact ? 56 : 96).padding(.trailing, 40)
                .frame(maxHeight: .infinity, alignment: .leading)
                .frame(width: layout.isCompact ? 480 : 620, alignment: .leading)
                .background(Theme.rail)
            Rectangle().fill(Theme.line).frame(width: 1)
            choice
                .padding(.horizontal, layout.isCompact ? 48 : 80)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }

    private var promise: some View {
        VStack(alignment: .leading, spacing: 0) {
            PruneMark().frame(height: 70)
            Text(tr("See what fills your Mac, then clean it up", "Lihat apa yang memenuhi Mac kamu, lalu rapikan"))
                .font(.system(size: layout.isCompact ? 32 : 40, weight: .bold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 32)
            VStack(alignment: .leading, spacing: 24) {
                point("eye", tr("Looks first", "Melihat dulu"),
                      tr("Nothing is deleted until you confirm it.", "Tidak ada yang dihapus sebelum kamu konfirmasi."))
                point("lock", tr("Stays on this Mac", "Tetap di Mac ini"),
                      tr("No account, no server and no tracking.", "Tanpa akun, server, atau pelacakan."))
                point("doc.text.magnifyingglass", tr("Reads names, sizes and dates", "Membaca nama, ukuran, dan tanggal"),
                      tr("In git projects, git also checks which files changed.", "Di proyek git, git juga memeriksa file mana yang berubah."))
            }
            .padding(.top, 40)
            LanguageSwitch().frame(width: 208).padding(.top, 48)
        }
    }

    private func point(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.green)
                .frame(width: 36, height: 36)
                .background(Theme.green.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Text(detail).font(.system(size: 13.5)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var choice: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(tr("Where should Prune look for your work?", "Di mana Prune boleh mencari pekerjaanmu?"))
                .font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.bottom, 6)
            option("sparkle.magnifyingglass", tr("Find it for me", "Carikan otomatis"),
                   tr("Looks for projects in your home folder, and for recent work in Desktop, Documents and Downloads. macOS asks your permission for those three. Say no and they are skipped.",
                      "Mencari proyek di folder home, dan pekerjaan terbaru di Desktop, Documents, dan Downloads. macOS akan minta izin untuk ketiganya. Kalau ditolak, folder itu dilewati."),
                   prominent: true) { state.start() }
            option("folder.badge.plus", tr("I choose the folders", "Saya pilih foldernya"),
                   tr("Looks for work only in the folders you pick, on an external disk too.", "Hanya mencari pekerjaan di folder yang kamu pilih, termasuk di disk eksternal."),
                   prominent: false) {
                let folders = FolderPanel.pick()
                if !folders.isEmpty { state.start(with: folders) }
            }
            Text(tr("Either way, Prune also measures caches, apps and hidden folders. You can change this later on the Work screen.",
                    "Apa pun pilihannya, Prune juga mengukur cache, app, dan folder tersembunyi. Pilihan ini bisa diganti nanti di layar Pekerjaan."))
                .font(.system(size: 13)).lineSpacing(2).foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
        .frame(maxWidth: 520, alignment: .leading)
    }

    private func option(_ symbol: String, _ title: String, _ detail: String, prominent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 16) {
                Image(systemName: symbol).font(.system(size: 18, weight: .medium)).frame(width: 26, height: 24)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 16, weight: .semibold))
                    Text(detail).font(.system(size: 13.5)).lineSpacing(2).multilineTextAlignment(.leading)
                        .foregroundStyle(prominent ? .white.opacity(0.88) : Theme.dim)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).frame(height: 24)
            }
            .foregroundStyle(prominent ? .white : Theme.ink)
            .padding(20)
            .background(prominent ? Theme.brand : Theme.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay { if !prominent { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}
