import PruneCore
import SwiftUI

/// A short walk past the parts that matter most. Shown after the very first scan, and again from the settings.
enum TourStop: Int, CaseIterable {
    case menu, scan, clean, folders, plan, settings

    /// The screen it is on.
    var section: Section {
        switch self {
        case .menu, .scan, .clean, .settings: .overview
        case .folders, .plan: .work
        }
    }

    var title: String {
        switch self {
        case .menu: tr("Everything is up here", "Semua menu ada di sini")
        case .scan: tr("Scan whenever you like", "Pindai kapan saja")
        case .clean: tr("A good place to start", "Mulai dari sini dulu")
        case .folders: tr("Tidy up a folder", "Rapikan isi folder")
        case .plan: tr("You always decide", "Keputusan tetap di kamu")
        case .settings: tr("Need this again?", "Mau lihat lagi?")
        }
    }

    var text: String {
        switch self {
        case .menu: tr("Clean, Optimize, Uninstall and more. Hold the mouse over an icon to see its name.",
                       "Ada Bersihkan, Optimalkan, Uninstall, dan lainnya. Arahkan mouse ke ikon untuk melihat namanya.")
        case .scan: tr("Prune looks at your Mac again. A scan only looks, it never deletes anything.",
                       "Prune memeriksa Mac kamu lagi. Memindai cuma melihat, tidak ada yang dihapus.")
        case .clean: tr("Temporary files and finished work that can safely go. Click the card to see what is in it.",
                        "Isinya file sementara dan pekerjaan selesai yang aman dihapus. Klik kartunya untuk melihat daftarnya.")
        case .folders: tr("Open Downloads or any other folder. Prune sorts what is in it into groups, so you need not check files one by one.",
                          "Buka Downloads atau folder lain. Isinya sudah dikelompokkan Prune, jadi kamu tidak perlu cek file satu-satu.")
        case .plan: tr("What you tick is added up here. Prune shows the list and asks before anything goes.",
                       "Yang kamu centang dijumlahkan di sini. Prune selalu menampilkan daftarnya dan bertanya dulu sebelum menghapus.")
        case .settings: tr("This tour, dark mode and the language are in the settings.",
                           "Tur ini, mode gelap, dan pilihan bahasa ada di pengaturan.")
        }
    }
}

private struct TourStops: PreferenceKey {
    static let defaultValue: [TourStop: Anchor<CGRect>] = [:]
    static func reduce(value: inout [TourStop: Anchor<CGRect>], nextValue: () -> [TourStop: Anchor<CGRect>]) { value.merge(nextValue()) { first, _ in first } }
}

extension View {
    /// Where the tour points when it gets there.
    func tourStop(_ stop: TourStop?) -> some View {
        anchorPreference(key: TourStops.self, value: .bounds) { bounds in stop.map { [$0: bounds] } ?? [:] }
    }

    func showsTour() -> some View {
        overlayPreferenceValue(TourStops.self) { TourOverlay(stops: $0) }
    }
}

private struct TourOverlay: View {
    @Environment(AppState.self) private var state
    let stops: [TourStop: Anchor<CGRect>]

    var body: some View {
        if let stop = state.tour {
            GeometryReader { window in
                // Without its target, such as while a number is still being read, the words stand in the middle.
                let target = stops[stop].map { window[$0].insetBy(dx: -8, dy: -8) }
                ZStack(alignment: .topLeading) {
                    Path { path in
                        path.addRect(CGRect(origin: .zero, size: window.size))
                        if let target { path.addRoundedRect(in: target, cornerSize: CGSize(width: 16, height: 16)) }
                    }
                    .fill(.black.opacity(0.5), style: FillStyle(eoFill: true))
                    // Clicks belong to the tour until it is over.
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)
                    TourCard(stop: stop).offset(place(target, in: window.size))
                }
                .animation(.easeInOut(duration: 0.25), value: stop)
            }
        }
    }

    /// Under its target, or above it when there is no room.
    private func place(_ target: CGRect?, in window: CGSize) -> CGSize {
        let card = TourCard.size
        guard let target else { return CGSize(width: (window.width - card.width) / 2, height: (window.height - card.height) / 2) }
        let x = min(max(target.midX - card.width / 2, 16), window.width - card.width - 16)
        let below = target.maxY + 14
        return CGSize(width: x, height: below + card.height + 16 <= window.height ? below : max(target.minY - card.height - 14, 16))
    }
}

private struct TourCard: View {
    static let size = CGSize(width: 360, height: 196)
    @Environment(AppState.self) private var state
    let stop: TourStop

    var body: some View {
        let isLast = stop == TourStop.allCases.last
        VStack(alignment: .leading, spacing: 0) {
            Text(stop.title).font(.system(size: 18, weight: .bold)).foregroundStyle(Theme.ink)
            Text(stop.text).font(.system(size: 13.5)).lineSpacing(3).foregroundStyle(Theme.dim).padding(.top, 6)
            Spacer(minLength: 12)
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(TourStop.allCases, id: \.self) { Capsule().fill($0 == stop ? Theme.accent : Theme.track).frame(width: $0 == stop ? 16 : 6, height: 6) }
                }
                .accessibilityElement()
                .accessibilityLabel(tr("Step \(stop.rawValue + 1) of \(TourStop.allCases.count)", "Langkah \(stop.rawValue + 1) dari \(TourStop.allCases.count)"))
                Spacer(minLength: 0)
                if stop.rawValue > 0 {
                    Button(tr("Back", "Kembali")) { state.showTour(TourStop(rawValue: stop.rawValue - 1)) }.buttonStyle(QuietButtonStyle())
                }
                if !isLast {
                    Button(tr("Skip", "Lewati")) { state.showTour(nil) }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                }
                Button { state.showTour(TourStop(rawValue: stop.rawValue + 1)) } label: {
                    Text(isLast ? tr("Done", "Selesai") : tr("Next", "Lanjut")).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(height: 32)
                        .background(Theme.brand, in: RoundedRectangle(cornerRadius: 8)).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle()).keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        // On the shape alone: around the whole card, every word and button would cast one too.
        .background { RoundedRectangle(cornerRadius: 16).fill(Theme.surface).shadow(color: .black.opacity(0.25), radius: 24, y: 8) }
        .accessibilityAddTraits(.isModal)
    }
}
