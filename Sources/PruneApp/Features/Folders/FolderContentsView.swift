import AppKit
import PruneCore
import QuickLook
import SwiftUI

/// Everything in one folder. Prune groups it first, so the user picks a group instead of going through every file.
struct FolderContentsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let folder: URL
    @State private var looksAt: URL?

    private var browser: FolderBrowser { state.browser }
    private var contents: FolderContents? { browser.found[folder] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                header
                if let contents {
                    if contents.entries.isEmpty {
                        Text(contents.isReadable ? tr("This folder is empty.", "Folder ini kosong.")
                            : tr("Prune cannot read this folder. It was moved, its disk is not connected, or macOS does not allow it.",
                                 "Folder ini tidak bisa dibaca. Mungkin sudah dipindah, disknya belum tersambung, atau macOS tidak mengizinkan."))
                            .foregroundStyle(Theme.dim).padding(.horizontal, layout.gutter)
                    } else {
                        filled(contents)
                    }
                } else {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(tr("Reading this folder and comparing files…", "Membaca folder ini dan membandingkan file…")).foregroundStyle(Theme.dim)
                    }
                    .padding(.horizontal, layout.gutter)
                }
            }
            .padding(.bottom, 48)
        }
        .quickLookPreview($looksAt)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: -14) {
            BackLink(title: browser.group?.title(back: folder) ?? browser.path.dropLast().last?.lastPathComponent ?? tr("All work", "Semua pekerjaan")) { browser.back() }
                .padding(.horizontal, layout.gutter).padding(.top, 22)
            ScreenHeader(title: folder.lastPathComponent, subtitle: contents.map { counted($0.entries.count, "item", "isi") + ", " + ByteFormat.gigabytes($0.bytes) } ?? "") {
                HStack(spacing: 8) {
                    if let work = state.folderWork(at: folder) {
                        let isFinished = state.progress(of: work) == .finished
                        Button { state.setFinished(work, !isFinished) } label: {
                            Label(isFinished ? tr("Not finished", "Belum selesai") : tr("Mark as finished", "Tandai selesai"),
                                  systemImage: isFinished ? "arrow.uturn.backward" : "checkmark")
                        }
                    }
                    Button { NSWorkspace.shared.open(folder) } label: { Label(tr("Open in Finder", "Buka di Finder"), systemImage: "folder") }
                    Button { Task { await browser.read(folder) } } label: { Image(systemName: "arrow.clockwise") }
                        .help(tr("Read again", "Baca ulang")).accessibilityLabel(tr("Read again", "Baca ulang"))
                        .disabled(browser.reading.contains(folder))
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
    }

    @ViewBuilder private func filled(_ contents: FolderContents) -> some View {
        KindCards(contents: contents).padding(.horizontal, layout.gutter)
        if layout.isCompact {
            // Below a long list nobody would see the panel. The plan bar shows the total.
            list(contents).padding(.horizontal, layout.gutter)
        } else {
            SplitView { list(contents) } right: { FolderSidePanel(looksAt: $looksAt) }.padding(.horizontal, layout.gutter)
        }
    }

    private func list(_ contents: FolderContents) -> some View {
        let ofKind = contents.entries.filter { browser.kind == nil || $0.kind == browser.kind }
        let hasGroups = ofKind.contains { $0.group != .rest }
        let order = browser.order == .groups && !hasGroups ? .biggest : browser.order
        let isSearching = !browser.query.trimmingCharacters(in: .whitespaces).isEmpty
        let showsGroups = order == .groups && browser.group == nil && !isSearching
        let entries = arranged(ofKind, order)
        return VStack(alignment: .leading, spacing: 18) {
            FolderTools(order: order, hasGroups: hasGroups, showsLook: !showsGroups)
            if showsGroups {
                GroupCards(entries: ofKind)
            } else {
                PickAllRow(entries: entries, group: isSearching ? nil : browser.group)
                if entries.isEmpty {
                    Text(tr("Nothing here matches.", "Tidak ada yang cocok.")).foregroundStyle(Theme.dim)
                } else {
                    ForEach(sections(entries, order), id: \.title) { section in
                        VStack(alignment: .leading, spacing: 10) {
                            if !section.title.isEmpty {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(section.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                                    Text(counted(section.entries.count, "item", "isi") + ", " + ByteFormat.gigabytes(section.entries.total))
                                        .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                                }
                            }
                            if browser.look == .grid { EntryGrid(entries: section.entries, open: open, look: look) }
                            else { EntryList(entries: section.entries, open: open, look: look) }
                        }
                    }
                }
            }
        }
    }

    private func arranged(_ entries: [FolderEntry], _ order: FolderBrowser.Order) -> [FolderEntry] {
        let query = browser.query.trimmingCharacters(in: .whitespaces)
        let shown = entries.filter { entry in
            query.isEmpty ? order != .groups || browser.group == nil || entry.group == browser.group : entry.name.localizedCaseInsensitiveContains(query)
        }
        return switch order {
        case .groups, .biggest: shown
        case .oldest: shown.sorted { $0.touchedAt < $1.touchedAt }
        case .name: shown.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    /// Oldest first is easier to read with the months above it, unless nearly every file has a month of its own.
    private func sections(_ entries: [FolderEntry], _ order: FolderBrowser.Order) -> [(title: String, entries: [FolderEntry])] {
        guard order == .oldest else { return [("", entries)] }
        let months = DateFormatter()
        months.locale = Language.current.locale
        months.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        var sections: [(title: String, entries: [FolderEntry])] = []
        for entry in entries {
            let title = months.string(from: entry.touchedAt)
            if sections.last?.title == title { sections[sections.count - 1].entries.append(entry) } else { sections.append((title, [entry])) }
        }
        return entries.count >= sections.count * 3 ? sections : [("", entries)]
    }

    private func open(_ entry: FolderEntry) {
        if entry.kind == .folder { browser.open(entry.url) }
        else if layout.isCompact { look(entry) }
        else { browser.shown = entry }
    }

    private func look(_ entry: FolderEntry) { looksAt = entry.url }
}

private extension FolderEntry.Group {
    /// The way back from one group is the folder it belongs to.
    func title(back folder: URL) -> String { tr("All groups in ", "Semua kelompok di ") + folder.lastPathComponent }
}

/// Which kind of file to look at.
private struct KindCards: View {
    @Environment(AppState.self) private var state
    let contents: FolderContents

    var body: some View {
        @Bindable var browser = state.browser
        let kinds = contents.entries.byKind
        ToolCards(cards: [ToolCard(id: FolderEntry.Kind?.none, symbol: "square.stack.3d.up", title: tr("All", "Semua"),
                                   note: ByteFormat.gigabytes(contents.bytes), value: "\(contents.entries.count)")]
            + kinds.map { ToolCard(id: Optional($0.kind), symbol: $0.kind.symbol, title: $0.kind.title, note: ByteFormat.gigabytes($0.bytes), value: "\($0.count)") },
            selection: $browser.kind)
            .onChange(of: kinds.map(\.kind)) { _, left in
                if let kind = browser.kind, !left.contains(kind) { browser.kind = nil }
            }
    }
}

/// Order, search, and grid or list.
private struct FolderTools: View {
    @Environment(AppState.self) private var state
    let order: FolderBrowser.Order
    let hasGroups: Bool
    let showsLook: Bool

    private var orders: [(value: FolderBrowser.Order, name: String)] {
        (hasGroups ? [(.groups, tr("Groups", "Kelompok"))] : [])
            + [(.biggest, tr("Biggest", "Terbesar")), (.oldest, tr("Oldest", "Terlama")), (.name, tr("Name", "Nama"))]
    }

    var body: some View {
        @Bindable var browser = state.browser
        HStack(spacing: 10) {
            SegmentSwitch(label: tr("Order", "Urutan"), options: orders, selection: order) { browser.order = $0 }
                .frame(width: CGFloat(orders.count) * 86)
            Spacer(minLength: 0)
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(Theme.dim)
                TextField("", text: $browser.query).textFieldStyle(.plain).font(.system(size: 13)).foregroundStyle(Theme.ink)
                    .accessibilityLabel(tr("Search by name", "Cari nama file"))
                    .background(alignment: .leading) {
                        if browser.query.isEmpty { Text(tr("Search by name", "Cari nama file")).font(.system(size: 13)).foregroundStyle(Theme.dim).allowsHitTesting(false) }
                    }
            }
            .padding(.horizontal, 10).frame(width: 210, height: 32)
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
            if showsLook {
                HStack(spacing: 2) { look(.grid, "square.grid.2x2", tr("Grid", "Grid")); look(.list, "list.bullet", tr("List", "Daftar")) }
                    .padding(3).background(Theme.selected, in: RoundedRectangle(cornerRadius: 9))
            }
        }
    }

    private func look(_ look: FolderBrowser.Look, _ symbol: String, _ name: String) -> some View {
        let isOn = state.browser.look == look
        return Button { state.browser.look = look } label: {
            Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(isOn ? Theme.ink : Theme.dim)
                .frame(width: 34, height: 26)
                .background { if isOn { RoundedRectangle(cornerRadius: 6.5).fill(Theme.raised) } }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle()).help(name).accessibilityLabel(name).accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

/// Ticks everything that is on screen, or takes the ticks off again.
private struct PickAllRow: View {
    @Environment(AppState.self) private var state
    let entries: [FolderEntry]
    /// Set while one group is open.
    let group: FolderEntry.Group?

    var body: some View {
        let open = entries.filter { $0.blocker == nil }
        let isAll = !open.isEmpty && open.allSatisfy(state.browser.isTicked)
        // What nothing speaks against is for the user to go through.
        let offersAll = !open.isEmpty && group != .rest && (group != nil || state.browser.kind != nil || !state.browser.query.isEmpty)
        if group != nil || offersAll { HStack(spacing: 12) {
            if let group {
                VStack(alignment: .leading, spacing: 3) {
                    Text(group.title).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.ink)
                    Text(group.reason).font(.system(size: 13)).foregroundStyle(Theme.dim)
                }
                Spacer(minLength: 0)
            }
            if offersAll {
                Button { state.tick(open, !isAll) } label: {
                    Label(isAll ? tr("Untick all", "Lepas semua centang") : tr("Tick all ", "Centang semua ") + "\(open.count)", systemImage: isAll ? "xmark" : "checkmark")
                }
                .buttonStyle(QuietButtonStyle(isTinted: !isAll))
                .disabled(state.isRunningPlan)
            }
        } }
    }
}

// MARK: Groups

private struct GroupCards: View {
    @Environment(\.layout) private var layout
    let entries: [FolderEntry]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
            ForEach(FolderEntry.Group.allCases, id: \.self) { group in
                let own = entries.filter { $0.group == group }
                if !own.isEmpty { GroupCard(group: group, entries: own) }
            }
        }
    }
}

private struct GroupCard: View {
    @Environment(AppState.self) private var state
    let group: FolderEntry.Group
    let entries: [FolderEntry]
    @State private var isHovered = false

    private var ticked: Int { entries.filter(state.browser.isTicked).count }

    var body: some View {
        let isAll = ticked == entries.count
        VStack(alignment: .leading, spacing: 0) {
            Button { state.browser.group = group } label: {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 7) {
                        ForEach(samples) { FilePreview(entry: $0, height: 80, symbolSize: 24, isOnCard: true)
                            .clipShape(RoundedRectangle(cornerRadius: 9)) }
                    }
                    Text(group.title).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink).padding(.top, 12)
                    Text(counted(entries.count, "item", "isi") + ". " + group.reason).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        .multilineTextAlignment(.leading).lineLimit(3).padding(.top, 2)
                    Spacer(minLength: 10)
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .help(tr("See what is in this group", "Lihat isi kelompok ini"))
            HStack(alignment: .center) {
                button(isAll)
                Spacer(minLength: 6)
                Text(ByteFormat.gigabytes(entries.total)).font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
        }
        .padding(16)
        .frame(height: 246)
        .background(group.tint.opacity(isHovered ? 0.17 : 0.12), in: RoundedRectangle(cornerRadius: 15))
        .overlay { if ticked > 0 { RoundedRectangle(cornerRadius: 15).strokeBorder(Theme.accent, lineWidth: 2) } }
        .onHover { isHovered = $0 }
    }

    /// Pictures say more than symbols, so those come first.
    private var samples: [FolderEntry] {
        let seen = entries.filter { [.picture, .video].contains($0.kind) }
        return Array((seen + entries.filter { ![.picture, .video].contains($0.kind) }).prefix(3))
    }

    @ViewBuilder private func button(_ isAll: Bool) -> some View {
        if group == .rest {
            small(tr("Look inside", "Lihat isinya"), "chevron.right", isOn: false) { state.browser.group = group }
        } else {
            small(isAll ? tr("Ticked", "Dicentang") : ticked > 0 ? tr("\(ticked) ticked", "\(ticked) dicentang") : tr("Tick all", "Centang semua"),
                  ticked > 0 ? "checkmark" : "plus", isOn: ticked > 0) { state.tick(entries, !isAll) }
                .disabled(state.isRunningPlan)
        }
    }

    private func small(_ title: String, _ symbol: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) { Image(systemName: symbol).font(.system(size: 11, weight: .semibold)); Text(title) }
                .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                .foregroundStyle(isOn ? .white : Theme.ink)
                .padding(.horizontal, 12).frame(height: 32)
                .background(isOn ? Theme.brand : Theme.surface, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityLabel(group.title + ": " + title)
    }
}

// MARK: Files

private struct EntryGrid: View {
    let entries: [FolderEntry]
    let open: (FolderEntry) -> Void
    let look: (FolderEntry) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 12)], spacing: 18) {
            ForEach(entries) { EntryTile(entry: $0, open: open, look: look) }
        }
    }
}

private struct EntryTile: View {
    @Environment(AppState.self) private var state
    let entry: FolderEntry
    let open: (FolderEntry) -> Void
    let look: (FolderEntry) -> Void

    var body: some View {
        let isTicked = state.browser.isTicked(entry)
        Button { open(entry) } label: {
            VStack(alignment: .leading, spacing: 0) {
                FilePreview(entry: entry, height: 122, symbolSize: 38)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .bottomTrailing) {
                        Text(ByteFormat.gigabytes(entry.bytes)).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.ink)
                            .padding(.horizontal, 8).frame(height: 22).background(Theme.surface, in: RoundedRectangle(cornerRadius: 6)).padding(8)
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 12).strokeBorder(isTicked || state.browser.shown?.id == entry.id ? Theme.accent : .clear, lineWidth: 2)
                    }
                Text(entry.name).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle).padding(.top, 7)
                Text(entry.lastUsed).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1).padding(.top, 1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .overlay(alignment: .topLeading) { EntryTick(entry: entry).padding(4) }
        .contextMenu { EntryMenu(entry: entry, look: look) }
        .help(entry.name + "\n" + entry.about)
    }
}

private struct EntryList: View {
    @Environment(\.layout) private var layout
    let entries: [FolderEntry]
    let open: (FolderEntry) -> Void
    let look: (FolderEntry) -> Void

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(entries) { entry in
                HStack(spacing: 6) {
                    EntryTick(entry: entry)
                    Button { open(entry) } label: {
                        HStack(spacing: 14) {
                            FilePreview(entry: entry, width: 38, height: 38, symbolSize: 15).clipShape(RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.name).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Theme.ink).truncationMode(.middle)
                                Text(entry.about).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                            }
                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            Text(entry.lastUsed).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1).frame(width: 210, alignment: .leading)
                            Text(ByteFormat.gigabytes(entry.bytes)).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Theme.ink).monospacedDigit()
                                .frame(width: 70, alignment: .trailing)
                            Image(systemName: entry.kind == .folder ? "chevron.right" : "eye").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faint).frame(width: 18)
                        }
                        .padding(.vertical, 8).contentShape(Rectangle())
                    }
                    .buttonStyle(RowStyle())
                    .contextMenu { EntryMenu(entry: entry, look: look) }
                }
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

private struct EntryTick: View {
    @Environment(AppState.self) private var state
    let entry: FolderEntry

    var body: some View {
        let isTicked = state.browser.isTicked(entry)
        Button { state.tick([entry], !state.browser.isTicked(entry)) } label: {
            Group {
                if entry.blocker == nil { CheckBox(isOn: isTicked) } else { Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(Theme.dim).frame(width: 16, height: 16) }
            }
            .padding(7).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle(fadesWhenDisabled: false))
        .disabled(entry.blocker != nil || state.isRunningPlan)
        .help(entry.whyNot ?? (isTicked ? tr("In the plan. Click to keep it.", "Ada di rencana. Klik untuk menyimpannya.") : tr("Add to plan", "Masukkan ke rencana")))
        .accessibilityLabel(tr("Delete \(entry.name)", "Hapus \(entry.name)"))
        .accessibilityAddTraits(isTicked ? .isSelected : [])
    }
}

private struct EntryMenu: View {
    let entry: FolderEntry
    let look: (FolderEntry) -> Void

    var body: some View {
        Button(tr("Quick Look", "Lihat cepat")) { look(entry) }
        Button(tr("Show in Finder", "Tampilkan di Finder"), action: entry.showInFinder)
    }
}

// MARK: Side

/// The file that was clicked, large enough to recognise, above what is ticked.
private struct FolderSidePanel: View {
    @Environment(AppState.self) private var state
    @Binding var looksAt: URL?

    var body: some View {
        let ticked = state.browser.ticked.values
        let kinds = ticked.byKind.sorted { $0.bytes > $1.bytes }
        VStack(alignment: .leading, spacing: 14) {
            if let shown = state.browser.shown { preview(shown) }
            SidePanel(title: tr("What you picked", "Yang kamu pilih"), headline: ByteFormat.gigabytes(kinds.reduce(0) { $0 + $1.bytes }),
                      caption: ticked.isEmpty ? tr("Nothing ticked yet", "Belum ada yang dicentang") : counted(ticked.count, "item", "file atau folder"),
                      bar: kinds.map { (share: Double($0.bytes), color: $0.kind.tint) },
                      lines: kinds.map { .init(id: "\($0.kind.title), \($0.count)", color: $0.kind.tint, value: ByteFormat.gigabytes($0.bytes)) },
                      note: tr("Prune ticks nothing here for you. You choose next: the Trash, or delete for good.",
                               "Prune tidak mencentang apa pun di sini. Nanti kamu pilih: ke Trash atau hapus permanen."))
        }
    }

    private func preview(_ entry: FolderEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            FilePreview(entry: entry, height: 190, symbolSize: 54).clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(2).truncationMode(.middle)
                Text(ByteFormat.gigabytes(entry.bytes) + ", " + entry.lastUsed).font(.system(size: 13)).foregroundStyle(Theme.dim)
                Text(entry.whyNot ?? entry.about).font(.system(size: 13)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Button { looksAt = entry.url } label: { Label(tr("Quick Look", "Lihat cepat"), systemImage: "eye") }
                Button(tr("Show in Finder", "Tampilkan di Finder"), action: entry.showInFinder)
            }
            .buttonStyle(QuietButtonStyle())
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 16))
        .glassEdge(radius: 16)
    }
}
