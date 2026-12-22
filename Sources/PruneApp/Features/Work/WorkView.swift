import AppKit
import PruneCore
import SwiftUI

struct WorkView: View {
    @Environment(AppState.self) private var state

    @Environment(\.layout) private var layout

    // The header scrolls with the list, so both keep the same width when a scroll bar takes space.
    var body: some View {
        if let opened = state.openWork.first(where: { $0.worktree.path == state.openedWork }) {
            WorkDetailView(item: opened)
        } else if let opened = state.folders.first(where: { $0.url.path == state.openedWork }) {
            FolderDetailView(folder: opened)
        } else {
            list
        }
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                HStack(alignment: .top, spacing: 0) {
                    ScreenHeader(title: title, subtitle: subtitle)
                    Spacer(minLength: 0)
                    Button {
                        Task { await state.scanWork() }
                    } label: {
                        Label(tr("Scan again", "Pindai ulang"), systemImage: "arrow.clockwise")
                    }
                    .fixedSize()
                    .disabled(state.isScanningWork)
                    .pointingHand(!state.isScanningWork)
                    .padding(.top, layout.isCompact ? 66 : 69)
                    .padding(.trailing, layout.gutter)
                }
                content.padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
    }

    private var title: String {
        guard state.work != nil else { return tr("Work", "Pekerjaan") }
        if state.openWork.isEmpty {
            return state.folders.isEmpty ? tr("No open work", "Tidak ada pekerjaan terbuka")
                : tr("What you worked on lately", "Yang baru kamu kerjakan")
        }
        let projects = Set(state.openWork.map(\.repo)).count
        return counted(state.openWork.count, "open task", "pekerjaan terbuka") + tr(" in ", " di ") + counted(projects, "project", "proyek")
    }

    private var subtitle: String {
        state.openWork.isEmpty
            ? tr("Folders and files you changed in the last 30 days.", "Folder dan file yang kamu ubah dalam 30 hari terakhir.")
            : tr("Each task is a copy of a project (a git worktree) opened for one job.", "Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.")
    }

    @ViewBuilder private var content: some View {
        if state.work == nil {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(tr("Looking for your projects…", "Mencari pekerjaan kamu…")).foregroundStyle(Theme.dim)
            }
        } else if state.openWork.isEmpty, state.folders.isEmpty {
            Text(tr("Nothing changed in Desktop, Documents or Downloads in the last 30 days, and no git project has an open worktree.",
                    "Tidak ada yang berubah di Desktop, Documents, atau Downloads dalam 30 hari terakhir, dan tidak ada proyek git yang punya worktree terbuka."))
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: 520, alignment: .leading)
        } else {
            ForEach(WorkCategory.allCases, id: \.self) { category in
                let rows = state.openWork.filter { $0.category() == category }
                if !rows.isEmpty {
                    WorkGroupView(category: category, items: rows)
                }
            }
            if !state.folders.isEmpty { FolderGroupView(folders: state.folders) }
        }
    }
}

private struct WorkGroupView: View {
    let category: WorkCategory
    let items: [WorkItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: category.title, remark: counted(items.count, "task", "pekerjaan"))
            ForEach(items, id: \.worktree.path) { item in
                WorkRow(item: item, category: category)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

private struct WorkRow: View {
    @Environment(AppState.self) private var state
    let item: WorkItem
    let category: WorkCategory

    private var size: String? {
        state.storage?.worktrees[item.worktree.path].map(ByteFormat.gigabytes)
    }

    var body: some View {
        Button { state.open(item) } label: {
            TaskRow(symbol: category.symbol, tint: category.tint, title: item.displayName,
                    subtitle: item.subtitle(short: false), shortSubtitle: item.subtitle(short: true),
                    reasonSymbol: category.reasonSymbol, reason: item.reason, size: size)
        }
            .buttonStyle(RowStyle())
            .help(item.worktree.path)
            .contextMenu { menu }
    }

    @ViewBuilder private var menu: some View {
        Button(tr("Show in Finder", "Tampilkan di Finder")) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.worktree.path)])
        }
        .disabled(item.state == .missing)
        Button(tr("Copy branch name", "Salin nama branch")) { copy(item.worktree.branch ?? "") }
            .disabled(item.worktree.branch == nil)
        Button(tr("Copy folder path", "Salin lokasi folder")) { copy(item.worktree.path) }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// One line of work: icon, name, what is going on, size.
struct TaskRow: View {
    @Environment(\.layout) private var layout
    let symbol: String
    let tint: Color
    let title: String
    let subtitle: String
    let shortSubtitle: String
    let reasonSymbol: String
    let reason: String
    let size: String?

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    Text(subtitle)
                    Text(shortSubtitle)
                }
                .font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: reasonSymbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(reason).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(2)
                    if layout.isCompact, let size {
                        Text(size).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Theme.ink)
                    }
                }
            }
            .frame(width: layout.reason, alignment: .leading)
            if !layout.isCompact {
                Text(size ?? "").font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 70, alignment: .trailing)
            }
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.faint)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

// MARK: - Wording

extension WorkCategory {
    var title: String {
        switch self {
        case .active: tr("In progress", "Sedang dikerjakan")
        case .done: tr("Finished, safe to delete", "Selesai, aman dihapus")
        case .needsCheck: tr("Needs a look", "Perlu dicek dulu")
        }
    }

    var symbol: String {
        switch self {
        case .active: "arrow.triangle.branch"
        case .done: "checkmark"
        case .needsCheck: "lock"
        }
    }

    var reasonSymbol: String {
        switch self {
        case .active: "pencil"
        case .done: "checkmark"
        case .needsCheck: "clock"
        }
    }

    var tint: Color {
        switch self {
        case .active: Theme.blue
        case .done: Theme.green
        case .needsCheck: Theme.amber
        }
    }
}

extension WorkItem {
    /// "fix/invoice-total" reads as "Invoice total".
    var displayName: String {
        guard let branch = worktree.branch else { return URL(fileURLWithPath: worktree.path).lastPathComponent }
        let words = (branch.split(separator: "/").last.map(String.init) ?? branch)
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    func subtitle(short: Bool) -> String {
        var text = repo.lastPathComponent
        if let lastCommit {
            text += (short ? ", " : tr(", last commit ", ", commit terakhir ")) + ago(lastCommit)
        }
        return text
    }

    var reason: String {
        let unsaved: String? = switch uncommittedFiles {
        case nil: tr("changes cannot be read", "perubahan tidak bisa dibaca")
        case 0?: nil
        case let count?: counted(count, "uncommitted file", "file belum disimpan")
        }
        if let program = runningProgram { return tr("In use by ", "Sedang dipakai ") + ProgramName.friendly(program) }
        switch state {
        case .missing: return tr("The folder is gone", "Foldernya sudah tidak ada")
        case .main: return tr("The project's main folder", "Folder utama proyek")
        case .merged:
            if let unsaved { return tr("Merged, \(unsaved)", "Sudah digabung, \(unsaved)") }
            if worktree.isLocked { return tr("Merged, but locked", "Sudah digabung, tapi dikunci") }
            guard let files = localOnlyFiles else { return tr("Merged, local files cannot be read", "Sudah digabung, file lokal tidak bisa dibaca") }
            guard let first = files.first else { return tr("Merged into the main version", "Sudah digabung ke versi utama") }
            return tr("Local files not copied: ", "File lokal belum disalin: ") + first
                + (files.count > 1 ? tr(" and \(files.count - 1) more", " dan \(files.count - 1) lagi") : "")
        case .noCommits: return unsaved ?? tr("Just made, no changes yet", "Baru dibuat, belum ada perubahan")
        case .detached: return isStale(now: Date()) ? tr("Not on any branch, untouched for long", "Tidak di branch mana pun, lama tidak disentuh") : tr("Not on any branch", "Tidak di branch mana pun")
        case .unmerged(let ahead):
            if isStale(now: Date()) { return tr("Not merged, untouched for long", "Belum digabung, lama tidak disentuh") }
            if let unsaved { return unsaved }
            return ahead.map { counted($0, "change", "perubahan") + tr(" not merged", " belum digabung") } ?? tr("Not merged", "Belum digabung")
        }
    }
}
