import PruneCore
import SwiftUI

/// The filter picked on the Work screen. It only changes what the list shows, never what is ticked.
enum WorkFilter: Hashable {
    case all, active, needsCheck, done, folders, pullRequests

    var category: WorkCategory? {
        switch self {
        case .active: .active
        case .needsCheck: .needsCheck
        case .done: .done
        case .all, .folders, .pullRequests: nil
        }
    }
}

private struct WorkCardCounts: Equatable {
    let all: Int
    let active: Int
    let needsCheck: Int
    let done: Int
    let folders: Int
    /// Folders to look through.
    let places: Int
    let showsPullRequests: Bool
    let pullRequests: Int?

    func isEnabled(_ filter: WorkFilter) -> Bool {
        switch filter {
        case .all: all > 0
        case .active: active > 0
        case .needsCheck: needsCheck > 0
        case .done: done > 0
        case .folders: places > 0
        case .pullRequests: showsPullRequests && (pullRequests.map { $0 > 0 } ?? true)
        }
    }
}

/// The cards at the top of the Work screen. Each one filters the list below.
struct WorkCards: View {
    @Environment(AppState.self) private var state
    @Binding var selection: WorkFilter

    private var counts: WorkCardCounts {
        func count(_ category: WorkCategory) -> Int {
            state.shownWork.filter { $0.category() == category }.count
        }
        let active = count(.active)
        let needsCheck = count(.needsCheck)
        let done = count(.done)
        let folders = state.allFolders.count
        return WorkCardCounts(
            all: state.shownWork.count + (state.workFolder == nil ? folders : 0),
            active: active,
            needsCheck: needsCheck,
            done: done,
            folders: folders,
            places: state.places.count,
            showsPullRequests: state.showsPullRequests,
            pullRequests: state.ownPullRequests?.count
        )
    }

    var body: some View {
        let counts = counts
        ToolCards(cards: cards(counts), selection: $selection)
            .onAppear { keepSelectionValid(counts) }
            .onChange(of: counts) { _, counts in keepSelectionValid(counts) }
    }

    private func keepSelectionValid(_ counts: WorkCardCounts) {
        if !counts.isEnabled(selection) {
            selection = .all
        }
    }

    private func cards(_ counts: WorkCardCounts) -> [ToolCard<WorkFilter>] {
        var cards: [ToolCard<WorkFilter>] = [
            ToolCard(id: WorkFilter.all, symbol: "square.stack.3d.up",
                     title: tr("All", "Semua"), note: tr("tasks and folders", "pekerjaan dan folder"),
                     value: "\(counts.all)", isEnabled: counts.all > 0),
            ToolCard(id: WorkFilter.active, symbol: "pencil",
                     title: tr("In progress", "Dikerjakan"), note: tr("still open", "masih terbuka"),
                     value: "\(counts.active)", isEnabled: counts.active > 0),
            ToolCard(id: WorkFilter.needsCheck, symbol: "lock",
                     title: tr("Needs a look", "Perlu dicek"), note: tr("check before deleting", "cek sebelum dihapus"),
                     value: "\(counts.needsCheck)", isEnabled: counts.needsCheck > 0),
            ToolCard(id: WorkFilter.done, symbol: "checkmark",
                     title: tr("Finished", "Selesai"), note: tr("safe to delete", "aman dihapus"),
                     value: "\(counts.done)", isEnabled: counts.done > 0),
            ToolCard(id: WorkFilter.folders, symbol: "folder",
                     title: tr("Folders", "Folder"), note: tr("look inside, tidy up", "lihat dan rapikan isinya"),
                     value: "\(counts.places)", isEnabled: counts.places > 0, tourStop: .folders),
        ]
        if counts.showsPullRequests {
            cards.append(
                ToolCard(id: WorkFilter.pullRequests, symbol: "arrow.triangle.pull",
                         title: tr("Pull requests", "Pull request"), note: tr("from GitHub", "dari GitHub"),
                         value: counts.pullRequests.map { "\($0)" },
                         isEnabled: counts.isEnabled(.pullRequests))
            )
        }
        return cards
    }
}

/// What the user ticked on the Work screen, beside the list.
struct WorkSidePanel: View {
    @Environment(AppState.self) private var state

    private struct Part: Identifiable {
        let id: String
        let name: String
        let bytes: Int64
        let color: Color
    }

    private var picked: [PlanItem] {
        state.planItems.filter { $0.isWorktree || $0.isOwnWork }
    }

    var body: some View {
        let items = picked
        let parts = parts(items)
        SidePanel(
            title: tr("What you picked", "Yang kamu pilih"),
            headline: ByteFormat.gigabytes(items.total),
            caption: caption(items),
            bar: parts.map { (share: Double($0.bytes), color: $0.color) },
            lines: parts.map { .init(id: $0.name, color: $0.color, value: ByteFormat.gigabytes($0.bytes)) },
            note: note(items)
        )
    }

    private func parts(_ items: [PlanItem]) -> [Part] {
        let sorted = items.sorted {
            $0.bytes == $1.bytes ? $0.name < $1.name : $0.bytes > $1.bytes
        }
        var parts = sorted.prefix(5).enumerated().map { index, item in
            let tint = item.isOwnWork ? Theme.blue : Theme.green
            return Part(id: item.id, name: item.name, bytes: item.bytes, color: fade(tint, index))
        }
        let rest = sorted.dropFirst(5)
        if !rest.isEmpty {
            let bytes = rest.reduce(0) { $0 + $1.bytes }
            parts.append(
                Part(id: "others", name: tr("Others", "Lainnya"), bytes: bytes, color: fade(Theme.dim, parts.count))
            )
        }
        return parts
    }

    /// Biggest first, fading out.
    private func fade(_ color: Color, _ index: Int) -> Color {
        color.opacity(max(1 - Double(index) * 0.22, 0.25))
    }

    private func caption(_ items: [PlanItem]) -> String {
        let unfinished = items.filter(\.isOwnWork).count
        let finished = items.filter(\.isWorktree).count
        if unfinished == 0, finished == 0 { return tr("Nothing ticked yet", "Belum ada yang dicentang") }
        var parts: [String] = []
        if unfinished > 0 { parts.append("\(unfinished) " + tr("not finished", "belum selesai")) }
        if finished > 0 { parts.append("\(finished) " + tr("finished", "sudah selesai")) }
        return parts.joined(separator: tr(" and ", " dan "))
    }

    private func note(_ items: [PlanItem]) -> String {
        if items.contains(where: \.isOwnWork) {
            return tr("Branches of unfinished work are kept. You choose next: the Trash, or delete for good.",
                      "Branch pekerjaan yang belum selesai tetap disimpan. Nanti kamu pilih: ke Trash atau hapus permanen.")
        }
        return tr("Only copies of merged work start ticked.", "Yang tercentang otomatis hanya salinan yang sudah digabung.")
    }
}
