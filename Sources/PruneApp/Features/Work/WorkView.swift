import AppKit
import PruneCore
import SwiftUI

struct WorkView: View {
    @Environment(AppState.self) private var state

    @Environment(\.layout) private var layout

    // The header scrolls with the list, so both keep the same width when a scroll bar takes space.
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                HStack(alignment: .top, spacing: 0) {
                    ScreenHeader(title: title, subtitle: "Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.")
                    Spacer(minLength: 0)
                    Button {
                        Task { await state.scanWork() }
                    } label: {
                        Label("Pindai ulang", systemImage: "arrow.clockwise")
                    }
                    .fixedSize()
                    .disabled(state.isScanningWork)
                    .padding(.top, layout.isCompact ? 66 : 69)
                    .padding(.trailing, layout.gutter)
                }
                content.padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
        }
    }

    private var title: String {
        guard state.work != nil else { return "Pekerjaan" }
        let projects = Set(state.openWork.map(\.repo)).count
        return state.openWork.isEmpty
            ? "Tidak ada pekerjaan terbuka"
            : "\(state.openWork.count) pekerjaan terbuka di \(projects) proyek"
    }

    @ViewBuilder private var content: some View {
        if state.work == nil {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Mencari proyek git di folder home…").foregroundStyle(Theme.dim)
            }
        } else if state.openWork.isEmpty {
            Text("Semua proyek hanya punya folder utamanya. Saat agent membuat worktree untuk sebuah tugas, tugas itu muncul di sini.")
                .foregroundStyle(Theme.dim)
                .frame(maxWidth: 520, alignment: .leading)
        } else {
            ForEach(WorkCategory.allCases, id: \.self) { category in
                let rows = state.openWork.filter { $0.category() == category }
                if !rows.isEmpty {
                    WorkGroupView(category: category, items: rows)
                }
            }
        }
    }
}

private struct WorkGroupView: View {
    let category: WorkCategory
    let items: [WorkItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(category.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(items.count) pekerjaan").font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            .padding(.bottom, 10)
            Rectangle().fill(Theme.ink.opacity(0.85)).frame(height: 1.5)
            ForEach(items, id: \.worktree.path) { item in
                WorkRow(item: item, category: category)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

private struct WorkRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let item: WorkItem
    let category: WorkCategory

    private var size: String? {
        state.storage?.worktrees[item.worktree.path].map(ByteFormat.gigabytes)
    }

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: category.symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(category.tint)
                .frame(width: 32, height: 32)
                .background(category.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(item.displayName).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink).lineLimit(1)
                ViewThatFits(in: .horizontal) {
                    Text(item.subtitle(short: false))
                    Text(item.subtitle(short: true))
                }
                .font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: category.reasonSymbol).font(.system(size: 11, weight: .semibold)).foregroundStyle(category.tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.reason).font(.system(size: 13)).foregroundStyle(Theme.dim)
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
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .help(item.worktree.path)
        .contextMenu {
            Button("Tampilkan di Finder") {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: item.worktree.path)])
            }
            .disabled(item.state == .missing)
            Button("Salin lokasi folder") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.worktree.path, forType: .string)
            }
        }
    }
}

// MARK: - Wording

extension WorkCategory {
    var title: String {
        switch self {
        case .active: "Sedang dikerjakan"
        case .done: "Selesai, aman dihapus"
        case .needsCheck: "Perlu dicek dulu"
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
            let ago = RelativeDateTimeFormatter()
            ago.locale = Locale(identifier: "id_ID")
            text += (short ? ", " : ", commit terakhir ") + ago.localizedString(for: lastCommit, relativeTo: Date())
                .replacingOccurrences(of: " yang lalu", with: " lalu")
        }
        return text
    }

    private static func friendlyName(_ program: String) -> String {
        switch program {
        case "claude": "Claude"
        case "zsh", "bash", "fish", "sh", "login": "terminal"
        default: program
        }
    }

    var reason: String {
        let unsaved: String? = switch uncommittedFiles {
        case nil: "perubahan tidak bisa dibaca"
        case 0?: nil
        case let count?: "\(count) file belum disimpan"
        }
        if let program = runningProgram { return "Sedang dipakai " + Self.friendlyName(program) }
        switch state {
        case .missing: return "Foldernya sudah tidak ada"
        case .main: return "Folder utama proyek"
        case .merged:
            if let unsaved { return "Sudah digabung, \(unsaved)" }
            if worktree.isLocked { return "Sudah digabung, tapi dikunci" }
            guard let files = localOnlyFiles else { return "Sudah digabung, file lokal tidak bisa dibaca" }
            guard let first = files.first else { return "Sudah digabung ke versi utama" }
            return "File lokal belum disalin: \(first)" + (files.count > 1 ? " dan \(files.count - 1) lagi" : "")
        case .noCommits: return unsaved ?? "Baru dibuat, belum ada perubahan"
        case .detached: return isStale(now: Date()) ? "Tidak di branch mana pun, lama tidak disentuh" : "Tidak di branch mana pun"
        case .unmerged(let ahead):
            if isStale(now: Date()) { return "Belum digabung, lama tidak disentuh" }
            if let unsaved { return unsaved }
            return ahead.map { "\($0) perubahan belum digabung" } ?? "Belum digabung"
        }
    }
}
