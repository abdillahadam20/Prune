import PruneCore
import SwiftUI

/// A folder that holds projects, with the tasks open in them.
struct WorkFolder: Identifiable {
    let path: String
    let items: [WorkItem]
    let servers: Int
    var id: String { path }

    var name: String {
        path == FileManager.default.homeDirectoryForCurrentUser.path ? tr("Home folder", "Folder home") : URL(fileURLWithPath: path).lastPathComponent
    }

    func count(_ category: WorkCategory) -> Int { items.filter { $0.category() == category }.count }
}

/// One card for every folder with projects. Picking one shows only what is going on there.
struct WorkFolderCards: View {
    @Environment(AppState.self) private var state

    var body: some View {
        let folders = state.workFolders
        if folders.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                GroupHeader(title: tr("By folder", "Per folder"),
                            note: tr("Projects in your home folder are found by themselves. Add another place with Choose folder.",
                                     "Proyek di folder home ditemukan otomatis. Tambah tempat lain lewat Pilih folder."))
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 215), spacing: 10, alignment: .top)], alignment: .leading, spacing: 10) {
                    ForEach(folders) { card($0) }
                }
            }
        }
    }

    private func card(_ folder: WorkFolder) -> some View {
        let isPicked = state.workFolder == folder.path
        return Button { state.workFolder = isPicked ? nil : folder.path } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: isPicked ? "folder.fill" : "folder").foregroundStyle(isPicked ? Theme.accent : Theme.dim)
                    Text(folder.name).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    if isPicked { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(Theme.dim) }
                }
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(WorkCategory.allCases, id: \.self) { category in
                        let count = folder.count(category)
                        if count > 0 { line(category.symbol, category.tint, "\(count) " + category.shortTitle) }
                    }
                    if folder.servers > 0 { line("network", Theme.violet, counted(folder.servers, "server running", "server jalan", plural: "servers running")) }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
            .background(isPicked ? Theme.accent.opacity(0.1) : Theme.rail, in: RoundedRectangle(cornerRadius: 12))
            .overlay { if isPicked { RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.accent, lineWidth: 1.5) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(NSString(string: folder.path).abbreviatingWithTildeInPath)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }

    private func line(_ symbol: String, _ tint: Color, _ text: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: symbol).font(.system(size: 10, weight: .semibold)).foregroundStyle(tint).frame(width: 14)
            Text(text).font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
        }
    }
}

private func counted(_ count: Int, _ one: String, _ indonesian: String, plural: String) -> String { "\(count) " + tr(count == 1 ? one : plural, indonesian) }

private extension WorkCategory {
    var shortTitle: String {
        switch self {
        case .active: tr("in progress", "dikerjakan")
        case .done: tr("finished, safe to delete", "selesai, aman dihapus")
        case .needsCheck: tr("to look at", "perlu dicek")
        }
    }
}
