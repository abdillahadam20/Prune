import PruneCore
import SwiftUI

/// Every folder the user can look through, with what fills it. A click opens it.
struct PlacesView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let places = state.places.sorted { size($0) > size($1) }
        let biggest = places.map(size).max() ?? 0
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Folders to tidy up", "Folder yang bisa dirapikan"), remark: counted(places.count, "folder", "folder"),
                        note: tr("Click a folder to see everything in it, sorted into groups. Nothing is ticked for you.",
                                 "Klik satu folder untuk melihat semua isinya, sudah dikelompokkan. Tidak ada yang dicentang otomatis."))
            ForEach(places, id: \.self) { place in
                PlaceRow(place: place, contents: state.browser.found[place], biggest: biggest,
                         isChosen: state.chosenRoots.contains(place))
                Rectangle().fill(Theme.line).frame(height: 1)
            }
            AddFolderRow()
        }
        .task(id: state.places) { await state.browser.readMissing(state.places) }
    }

    private func size(_ place: URL) -> Int64 { state.browser.found[place]?.bytes ?? 0 }
}

private struct PlaceRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let place: URL
    let contents: FolderContents?
    let biggest: Int64
    let isChosen: Bool

    private var subtitle: String {
        guard let contents else { return tr("Reading…", "Membaca…") }
        guard contents.isReadable else { return tr("Cannot be read", "Tidak bisa dibaca") }
        guard let newest = contents.entries.map(\.touchedAt).max() else { return tr("Empty", "Kosong") }
        return counted(contents.entries.count, "item", "isi") + tr(", last used ", ", dipakai ") + ago(newest)
    }

    var body: some View {
        HStack(spacing: 4) {
            Button { state.browser.open(place) } label: {
                HStack(spacing: 14) {
                    Image(systemName: "folder").font(.system(size: 19)).foregroundStyle(Theme.blue)
                        .frame(width: 44, height: 44)
                        .background(Theme.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(place.lastPathComponent).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(subtitle).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                    }
                    .lineLimit(1)
                    .frame(width: layout.isCompact ? 200 : 240, alignment: .leading)
                    if let contents {
                        KindBar(contents: contents, share: biggest > 0 ? Double(contents.bytes) / Double(biggest) : 0)
                        Text(ByteFormat.gigabytes(contents.bytes)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                            .monospacedDigit().frame(width: 74, alignment: .trailing)
                    } else {
                        Spacer(minLength: 0)
                        ProgressView().controlSize(.small)
                    }
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faint)
                }
                .frame(height: 84)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .help(place.path)
            if isChosen {
                Button { state.stopChecking(place) } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(Theme.dim)
                        .frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .help(tr("Remove from list. The folder itself stays where it is.", "Keluarkan dari daftar. Foldernya tetap ada di tempatnya."))
                .accessibilityLabel(tr("Remove from list", "Keluarkan dari daftar"))
            }
        }
    }
}

/// How the space in a folder is split over kinds of files.
private struct KindBar: View {
    let contents: FolderContents
    /// Of the widest bar in the list.
    let share: Double

    var body: some View {
        let parts = contents.entries.byKind.filter { $0.bytes > 0 }
        GeometryReader { box in
            let room = max(box.size.width * share - CGFloat(max(parts.count - 1, 0)) * 3, 0)
            HStack(spacing: 3) {
                ForEach(parts, id: \.kind) { part in
                    RoundedRectangle(cornerRadius: 5).fill(part.kind.tint)
                        .frame(width: max(room * Double(part.bytes) / Double(max(contents.bytes, 1)), 2))
                }
            }
        }
        .frame(height: 26)
        .accessibilityHidden(true)
    }
}

private struct AddFolderRow: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Button {
            let folders = FolderPanel.pick()
            Task { await state.choose(folders) }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus").font(.system(size: 18, weight: .medium)).foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 11))
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Add another folder", "Tambah folder lain")).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(tr("Any folder works, also on another disk.", "Folder mana pun bisa, termasuk di disk lain."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                }
                Spacer(minLength: 0)
            }
            .frame(height: 84)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
    }
}

/// What all these folders hold together.
struct PlacesSidePanel: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let found = state.places.compactMap { state.browser.found[$0] }
        let entries = found.flatMap(\.entries)
        let kinds = entries.byKind.sorted { $0.bytes > $1.bytes }
        SidePanel(title: tr("In all these folders", "Isi semua folder"), headline: ByteFormat.gigabytes(entries.total),
                  caption: counted(entries.count, "item", "file dan folder"),
                  bar: kinds.map { (share: Double($0.bytes), color: $0.kind.tint) },
                  lines: kinds.map { .init(id: $0.kind.title, color: $0.kind.tint, value: ByteFormat.gigabytes($0.bytes)) })
    }
}
