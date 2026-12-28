import PruneCore
import SwiftUI

struct CleanView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    private var part: CleanPart { state.cleanPart }

    var body: some View {
        if state.opensDocker {
            DockerView()
        } else if let opened = state.cleanItems.first(where: { $0.id == state.openedClean }) {
            CleanContentsView(item: opened)
        } else {
            list
        }
    }

    private var list: some View {
        @Bindable var state = state
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ScreenHeader(title: title, subtitle: subtitle)
                VStack(alignment: .leading, spacing: 24) {
                    if state.storage == nil {
                        measuring
                    } else {
                        ToolCards(cards: cards, selection: $state.cleanPart)
                        if let usage = state.usage {
                            SplitView { lists } right: { panel(usage) }
                        } else {
                            lists
                        }
                    }
                }
                .padding(.horizontal, layout.gutter)
            }
            .padding(.bottom, 48)
            // Not on the ScrollView: that would stop the scrolling too.
            .disabled(state.isRunningPlan)
        }
        .onChange(of: state.cleanItems.map(\.id)) { _, _ in
            if !isEnabled(part) { state.cleanPart = .all }
        }
    }

    private var title: String {
        guard let bytes = state.cleanable else { return tr("Clean", "Bersihkan") }
        return bytes == 0 ? tr("All clean", "Sudah bersih") : tr("\(ByteFormat.gigabytes(bytes)) can be freed", "\(ByteFormat.gigabytes(bytes)) bisa dibebaskan")
    }

    private var subtitle: String {
        state.cleanItems.isEmpty ? tr("Only things that are safe to delete show up here.", "Hanya yang aman dihapus yang muncul di sini.")
            : tr("Everything here is safe to delete. Untick what you want to keep, then click Clean at the bottom right.",
                 "Semua di sini aman dihapus. Hapus centang yang mau kamu simpan, lalu klik Bersihkan di kanan bawah.")
    }

    private var measuring: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(tr("Measuring sizes…", "Menghitung ukuran…")).foregroundStyle(Theme.dim)
        }
    }

    private var worktrees: [PlanItem] { state.cleanItems.filter(\.isWorktree) }
    private var caches: [PlanItem] { state.cleanItems.filter { $0.isCache || $0.isDocker } }
    private var developerCaches: [PlanItem] { caches.filter(isDeveloper) }
    private var appCaches: [PlanItem] { caches.filter(isAppCache) }

    private var developerKindNames: String {
        let found = Set(caches.compactMap(cacheKind))
        let tools = CacheKind.allCases.filter { $0 != .apps && found.contains($0) }.map(\.name)
        return (tools + (state.docker.isEmpty ? [] : ["Docker"])).joined(separator: ", ")
    }

    private func cacheKind(_ item: PlanItem) -> CacheKind? {
        if case .cache(let kind) = item.target { return kind }
        return nil
    }

    private func isDeveloper(_ item: PlanItem) -> Bool {
        guard let kind = cacheKind(item) else { return item.isDocker }
        return kind != .apps
    }

    private func isAppCache(_ item: PlanItem) -> Bool { cacheKind(item) == .apps }

    private func isEnabled(_ part: CleanPart) -> Bool {
        switch part {
        case .all: !state.cleanItems.isEmpty
        case .finished: !worktrees.isEmpty
        case .developer: !developerCaches.isEmpty
        case .apps: !appCaches.isEmpty
        }
    }

    private var cards: [ToolCard<CleanPart>] {
        [
            ToolCard(id: .all, symbol: "trash", title: tr("All", "Semua"), note: tr("safe to delete", "aman dihapus"),
                     value: ByteFormat.gigabytes(state.cleanItems.total), isEnabled: isEnabled(.all)),
            ToolCard(id: .finished, symbol: "checkmark", title: tr("Finished tasks", "Pekerjaan selesai"),
                     note: tr("copies of merged work", "salinan yang sudah digabung"),
                     value: ByteFormat.gigabytes(worktrees.total), isEnabled: isEnabled(.finished)),
            ToolCard(id: .developer, symbol: "chevron.left.forwardslash.chevron.right", title: tr("Developer caches", "Cache developer"),
                     note: developerKindNames, value: ByteFormat.gigabytes(developerCaches.total), isEnabled: isEnabled(.developer)),
            ToolCard(id: .apps, symbol: "macwindow", title: tr("App caches", "Cache app"),
                     note: "~/Library/Caches", value: ByteFormat.gigabytes(appCaches.total), isEnabled: isEnabled(.apps)),
        ]
    }

    private var shownCaches: [PlanItem] {
        switch part {
        case .all: caches
        case .finished: []
        case .developer: developerCaches
        case .apps: appCaches
        }
    }

    private var shownWorktrees: [PlanItem] {
        switch part {
        case .all, .finished: worktrees
        case .developer, .apps: []
        }
    }

    private var lists: some View {
        VStack(alignment: .leading, spacing: 32) {
            group(tr("Temporary files", "File sementara"),
                  remark: tr("apps make them again when needed", "app membuatnya lagi saat butuh"),
                  items: shownCaches,
                  empty: tr("No temporary files can be deleted right now.", "Tidak ada file sementara yang bisa dihapus sekarang."))
            if part == .all || part == .developer { DockerLink() }
            group(tr("Finished tasks", "Pekerjaan selesai"),
                  remark: shownWorktrees.isEmpty ? nil : "\(counted(shownWorktrees.count, "task", "pekerjaan")), \(ByteFormat.gigabytes(shownWorktrees.total))",
                  items: shownWorktrees,
                  empty: tr("No task is safe to delete yet.", "Belum ada pekerjaan yang aman dihapus."))
            note
        }
    }

    @ViewBuilder private func group(_ title: String, remark: String?, items: [PlanItem], empty: String) -> some View {
        if !items.isEmpty || part == .all {
            VStack(alignment: .leading, spacing: 0) {
                GroupHeader(title: title, remark: remark)
                if items.isEmpty {
                    Text(empty).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 16)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                let largest = items.map(\.bytes).max() ?? 1
                ForEach(items) { item in
                    CleanRow(item: item, share: Double(item.bytes) / Double(max(largest, 1)))
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
    }

    private func panel(_ usage: SystemUsage) -> some View {
        let ticked = state.cleanItems.filter(state.isPlanned)
        let freeing = ticked.total
        let freeAfter = usage.diskFree + freeing
        let usedAfter = max(usage.diskTotal - freeAfter, 0)
        let bar: [(share: Double, color: Color)] = [
            (Double(usedAfter), Theme.ink),
            (Double(freeing), Theme.green),
            (Double(usage.diskFree), Theme.track),
        ]
        let developer = ticked.filter(isDeveloper)
        let apps = ticked.filter(isAppCache)
        let tasks = ticked.filter(\.isWorktree)
        var lines: [SidePanel<EmptyView>.Line] = []
        if !developer.isEmpty {
            lines.append(.init(id: tr("Developer caches", "Cache developer"), color: Theme.blue,
                               value: ByteFormat.gigabytes(developer.total)))
        }
        if !apps.isEmpty {
            lines.append(.init(id: tr("App caches", "Cache app"), color: Theme.amber,
                               value: ByteFormat.gigabytes(apps.total)))
        }
        if !tasks.isEmpty {
            lines.append(.init(id: tr("Finished tasks", "Pekerjaan selesai"), color: Theme.green,
                               value: ByteFormat.gigabytes(tasks.total)))
        }
        return SidePanel(
            title: tr("Disk after cleaning", "Disk setelah dibersihkan"),
            headline: "\(ByteFormat.gigabytes(freeAfter)) \(tr("free", "kosong"))",
            caption: tr("now \(ByteFormat.gigabytes(usage.diskFree)) of \(ByteFormat.gigabytes(usage.diskTotal))",
                        "sekarang \(ByteFormat.gigabytes(usage.diskFree)) dari \(ByteFormat.gigabytes(usage.diskTotal))"),
            bar: bar,
            lines: lines,
            note: tr("Your documents, photos, passwords and app settings are not touched.",
                     "Dokumen, foto, password, dan pengaturan app tidak disentuh."))
    }

    private var note: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "lock").font(.system(size: 13))
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Tasks that are in use, have uncommitted files, or hold local files such as .env never show up here.", "Pekerjaan yang sedang dipakai, punya file yang belum di-commit, atau punya file lokal seperti .env tidak pernah muncul di sini."))
                Text(tr("Temporary files of open apps and of macOS are skipped. Quit an app to include its files.", "File sementara milik app yang sedang terbuka dan milik macOS dilewati. Tutup app-nya kalau mau ikut dibersihkan."))
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 13)).foregroundStyle(Theme.dim)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct CleanRow: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let item: PlanItem
    let share: Double

    private var tint: Color {
        switch item.target {
        case .worktree: Theme.green
        case .cache(let kind): kind == .apps ? Theme.amber : Theme.blue
        case .docker: Theme.blue
        case .dockerThing, .app, .uninstall, .task, .folder, .file: Theme.green
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            tickable
            Button { state.open(item) } label: {
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim)
                    .frame(width: 32, height: 36).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .help(tr("See inside", "Lihat isinya"))
            .accessibilityLabel(tr("See inside \(item.name)", "Lihat isi \(item.name)"))
        }
    }

    private var tickable: some View {
        let ticked = state.isPlanned(item)
        return Button { state.toggle(item) } label: {
            HStack(spacing: 14) {
                CheckBox(isOn: ticked)
                switch item.target {
                case .worktree(let work):
                    Image(systemName: "checkmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(tint)
                        .frame(width: 32, height: 32)
                        .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    label(item.name, work.subtitle(short: layout.isCompact))
                    if !layout.isCompact { effect(work.isMergedOnGitHub ? tr("Deletes the copy, keeps the branch", "Salinan dihapus, branch disimpan")
                        : tr("Deletes the copy and its branch", "Salinan dan branch-nya dihapus")).frame(width: 230, alignment: .leading) }
                case .cache(let kind):
                    temporary("folder.fill", "~/" + kind.path, tr("Rebuilt automatically", "Dibuat ulang otomatis"))
                case .docker(let part):
                    temporary("shippingbox.fill", part.detail, part == .buildCache ? tr("Rebuilt automatically", "Dibuat ulang otomatis") : tr("Not used now", "Sedang tidak dipakai"))
                case .dockerThing, .app, .uninstall, .task, .folder, .file:
                    EmptyView()
                }
                Text(ByteFormat.gigabytes(item.bytes)).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                    .frame(width: 72, alignment: .trailing)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(ticked ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder private func temporary(_ symbol: String, _ detail: String, _ after: String) -> some View {
        Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(tint)
            .frame(width: 32, height: 32)
            .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
        label(item.name, detail)
        if !layout.isCompact {
            effect(after).frame(width: 150, alignment: .leading)
            Capsule().fill(Theme.track)
                .overlay(alignment: .leading) { Capsule().fill(tint).frame(width: max(70 * share, 2)) }
                .frame(width: 70, height: 6)
        }
    }

    private func label(_ name: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
            Text(detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
        }
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func effect(_ text: String) -> some View {
        Text(text).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
    }
}
