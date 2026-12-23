import AppKit
import PruneCore
import SwiftUI

/// Shared frame and header of the cards on Home. The whole card opens its screen.
private struct HomeCard<Content: View>: View {
    @Environment(AppState.self) private var state
    let section: Section
    let symbol: String
    let title: String
    let background: Color
    let symbolColor: Color
    let titleColor: Color
    @ViewBuilder var content: Content

    var body: some View {
        Button { state.go(to: section) } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 8) {
                    Image(systemName: symbol)
                        .font(.system(size: 19))
                        .foregroundStyle(symbolColor)
                    Text(title)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(titleColor)
                        .lineLimit(1)
                }
                content
            }
            .padding(22)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(background, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(RowStyle())
        .accessibilityElement(children: .combine)
    }
}

struct CleanHomeCard: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HomeCard(section: .clean, symbol: Section.clean.symbol, title: Section.clean.title,
                 background: Theme.brand, symbolColor: .white, titleColor: .white) {
            content
        }
    }

    @ViewBuilder private var content: some View {
        if state.storage == nil {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small).tint(.white)
                Text(tr("Measuring sizes…", "Menghitung ukuran…"))
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(.top, 8)
        } else if let cleanable = state.cleanable, cleanable > 0 {
            ready(cleanable)
        } else {
            Text(tr("All clean", "Sudah bersih"))
                .font(.system(size: 64, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 6)
        }
    }

    private func ready(_ cleanable: Int64) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 20) {
                Text(ByteFormat.gigabytes(cleanable))
                    .font(.system(size: 64, weight: .bold))
                    .foregroundStyle(.white)
                    .fixedSize()
                Text(tr("safe to delete now. You see the list before anything goes.",
                        "aman dihapus sekarang. Kamu lihat dulu daftarnya sebelum ada yang hilang."))
                    .font(.system(size: 14))
                    .lineSpacing(2)
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: 270, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(tr("See and clean", "Lihat dan bersihkan"))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .padding(.horizontal, 18)
                .frame(height: 36)
                .background(.white, in: Capsule())
                .padding(.top, 8)
            Spacer(minLength: 4)
            if let storage = state.storage {
                CleanShareBar(storage: storage, doneBytes: state.doneWorkSize)
            }
        }
        .padding(.top, 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// What the cleanable bytes are made of: finished tasks, then the biggest caches, four parts at most.
private struct CleanShareBar: View {
    let storage: StorageScan
    let doneBytes: Int64

    private struct Part {
        let name: String
        let bytes: Int64
        let opacity: Double
    }

    private var parts: [Part] {
        var raw: [(name: String, bytes: Int64)] = []
        if doneBytes > 0 {
            raw.append((tr("Finished tasks", "Pekerjaan selesai"), doneBytes))
        }
        let caches = storage.caches
            .filter { $0.bytes > 0 }
            .sorted { $0.bytes > $1.bytes }
            .map { (name: $0.kind.name, bytes: $0.bytes) }
        if raw.count + caches.count <= 4 {
            raw += caches
        } else {
            let keep = max(4 - raw.count - 1, 0)
            raw += caches.prefix(keep)
            let rest = caches.dropFirst(keep).reduce(Int64(0)) { $0 + $1.bytes }
            if rest > 0 { raw.append((tr("Others", "Lainnya"), rest)) }
        }
        let opacities: [Double] = [1, 0.7, 0.45, 0.3]
        return raw.enumerated().map { index, item in
            Part(name: item.name, bytes: item.bytes, opacity: opacities[min(index, opacities.count - 1)])
        }
    }

    var body: some View {
        GeometryReader { box in
            let list = parts
            let total = Double(max(list.reduce(0) { $0 + $1.bytes }, 1))
            let gap: CGFloat = 3
            let room = max(box.size.width - CGFloat(max(list.count - 1, 0)) * gap, 0)
            let widths = list.map { max(room * Double($0.bytes) / total, 0) }
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: gap) {
                    ForEach(Array(list.enumerated()), id: \.offset) { index, part in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(.white.opacity(part.opacity))
                            .frame(width: widths[index], height: 26)
                    }
                }
                HStack(alignment: .top, spacing: gap) {
                    ForEach(Array(list.enumerated()), id: \.offset) { index, part in
                        VStack(alignment: .leading, spacing: 1) {
                            ViewThatFits(in: .horizontal) {
                                Text(part.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .fixedSize()
                                Color.clear.frame(height: 14)
                            }
                            .frame(height: 14, alignment: .leading)
                            Text(ByteFormat.gigabytes(part.bytes))
                                .font(.system(size: 11))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                                .frame(height: 13, alignment: .leading)
                        }
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: widths[index], alignment: .leading)
                    }
                }
            }
        }
        .frame(height: 58)
    }
}

struct DiskHomeCard: View {
    @Environment(AppState.self) private var state

    private struct Part: Identifiable {
        let id: String
        let name: String
        let bytes: Int64
        let color: Color
    }

    var body: some View {
        HomeCard(section: .diskMap, symbol: Section.diskMap.symbol, title: "Disk",
                 background: Theme.rail, symbolColor: Theme.ink, titleColor: Theme.ink) {
            VStack(alignment: .leading, spacing: 10) {
                if let usage = state.usage {
                    Text(usageLine(usage))
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.dim)
                        .lineLimit(1)
                    treemap(usage: usage)
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func usageLine(_ usage: SystemUsage) -> String {
        let used = max(usage.diskTotal - usage.diskFree, 0)
        return tr("\(ByteFormat.gigabytes(used)) used, \(ByteFormat.gigabytes(usage.diskFree)) free",
                  "\(ByteFormat.gigabytes(used)) terpakai, \(ByteFormat.gigabytes(usage.diskFree)) kosong")
    }

    private func parts(usage: SystemUsage) -> [Part] {
        let used = max(usage.diskTotal - usage.diskFree, 0)
        guard let storage = state.storage else {
            return [Part(id: "used", name: tr("Used", "Terpakai"), bytes: used, color: Theme.faint)]
        }
        let rest = max(used - storage.projects - storage.applications - storage.cacheTotal, 0)
        return [
            Part(id: "projects", name: tr("Projects", "Proyek"), bytes: storage.projects, color: Theme.blue),
            Part(id: "apps", name: tr("Apps", "Aplikasi"), bytes: storage.applications, color: Theme.violet),
            Part(id: "temporary", name: tr("Temporary files", "File sementara"), bytes: storage.cacheTotal, color: Theme.amber),
            Part(id: "system", name: tr("System and other", "Sistem dan lainnya"), bytes: rest, color: Theme.faint),
        ]
    }

    private func treemap(usage: SystemUsage) -> some View {
        let shown = parts(usage: usage).filter { $0.bytes > 0 }.sorted { $0.bytes > $1.bytes }
        return GeometryReader { box in
            let gap: CGFloat = 3
            let area = CGRect(x: 0, y: 0, width: max(box.size.width + gap, 1), height: max(box.size.height + gap, 1))
            let tiles = Treemap.tiles(shown.map { Double($0.bytes) }, in: area)
            ZStack(alignment: .topLeading) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, part in
                    if index < tiles.count {
                        let tile = tiles[index]
                        let width = max(tile.width - gap, 1)
                        let height = max(tile.height - gap, 1)
                        RoundedRectangle(cornerRadius: 8)
                            .fill(part.color.opacity(0.45))
                            .frame(width: width, height: height)
                            .overlay(alignment: .topLeading) {
                                ViewThatFits {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(part.name)
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(Theme.ink)
                                            .lineLimit(1)
                                            .fixedSize()
                                        Text(ByteFormat.gigabytes(part.bytes))
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(Theme.ink.opacity(0.75))
                                            .lineLimit(1)
                                            .fixedSize()
                                    }
                                    Text(part.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                        .lineLimit(1)
                                }
                                .padding(7)
                            }
                            .offset(x: tile.minX, y: tile.minY)
                    }
                }
            }
        }
    }
}

struct OptimizeHomeCard: View {
    @Environment(AppState.self) private var state

    private var topApps: [OpenApp] {
        Array((state.apps ?? []).sorted { $0.memory > $1.memory }.prefix(4))
    }

    private var summary: String {
        let idle = state.idleApps
        if !idle.isEmpty {
            let memory = idle.reduce(Int64(0)) { $0 + $1.memory }
            return counted(idle.count, "app", "app") + tr(" not in use, ", " tidak dipakai, ")
                + ByteFormat.appMemory(memory) + tr(" of memory", " memori")
        }
        guard let usage = state.usage else { return tr("Reading memory…", "Membaca memori…") }
        let percent = Int((Double(usage.memoryUsed) / Double(usage.memoryTotal) * 100).rounded())
        return tr("Memory \(percent)% used, ", "Memori terpakai \(percent)%, ")
            + (usage.swapUsed == 0 ? tr("no swap", "swap tidak dipakai") : "swap \(ByteFormat.memory(usage.swapUsed))")
    }

    var body: some View {
        HomeCard(section: .optimize, symbol: Section.optimize.symbol, title: Section.optimize.title,
                 background: Theme.amber.opacity(0.12), symbolColor: Theme.amber, titleColor: Theme.ink) {
            VStack(alignment: .leading, spacing: 10) {
                Text(summary)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
                if topApps.isEmpty {
                    Color.clear.frame(height: 44)
                } else {
                    memoryBar(topApps)
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func memoryBar(_ apps: [OpenApp]) -> some View {
        let total = Double(max(apps.reduce(Int64(0)) { $0 + $1.memory }, 1))
        return GeometryReader { box in
            let gap: CGFloat = 3
            let room = max(box.size.width - CGFloat(max(apps.count - 1, 0)) * gap, 0)
            HStack(spacing: gap) {
                ForEach(Array(apps.enumerated()), id: \.element.pid) { _, app in
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Theme.amber.opacity(0.35))
                        .frame(width: max(room * Double(app.memory) / total, 0), height: 44)
                        .overlay {
                            Text(app.name)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            .padding(.horizontal, 6)
                        }
                }
            }
        }
        .frame(height: 44)
    }
}

struct UninstallHomeCard: View {
    @Environment(AppState.self) private var state

    private var summary: String {
        guard let installed = state.installed else { return tr("Checking apps…", "Memeriksa app…") }
        let rare = state.rareApps
        if rare.isEmpty {
            return counted(installed.count, "app", "app")
                + tr(" installed, none rarely used", " terpasang, tidak ada yang jarang dipakai")
        }
        let size = ByteFormat.gigabytes(rare.reduce(Int64(0)) { $0 + $1.bytes })
        return counted(rare.count, "rarely used app", "app jarang dipakai") + ", " + size
    }

    var body: some View {
        let rare = Array(state.rareApps.prefix(3))
        HomeCard(section: .uninstall, symbol: Section.uninstall.symbol, title: Section.uninstall.title,
                 background: Theme.violet.opacity(0.12), symbolColor: Theme.violet, titleColor: Theme.ink) {
            VStack(alignment: .leading, spacing: 8) {
                Text(summary)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
                if !rare.isEmpty {
                    HStack(spacing: 10) {
                        ForEach(rare, id: \.url) { app in
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path))
                                .resizable()
                                .frame(width: 40, height: 40)
                                .accessibilityHidden(true)
                        }
                    }
                    Text(rare.map(\.name).joined(separator: ", "))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.dim)
                        .lineLimit(1)
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

/// A white box with a number and what it counts, used by Work and Git.
private struct StatBox: View {
    let count: Int
    let label: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(count)")
                .font(.system(size: 28, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.dim)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .frame(height: 62)
        .background(.white, in: RoundedRectangle(cornerRadius: 10))
    }
}

struct WorkHomeCard: View {
    @Environment(AppState.self) private var state

    private var boxes: [(count: Int, label: String, tint: Color)] {
        let work = state.openWork
        return [
            (work.filter { $0.category() == .active }.count, tr("in progress", "sedang dikerjakan"), Theme.blue),
            (work.filter { $0.category() == .needsCheck }.count, tr("needs a look", "perlu dicek"), Theme.amber),
            (work.filter { $0.category() == .done }.count, tr("finished", "selesai"), Theme.green),
        ]
    }

    private var summary: String {
        let work = state.openWork
        if work.isEmpty {
            return counted(state.activeFolders.count, "folder", "folder") + " " + tr("in progress", "sedang dikerjakan")
        }
        let projects = Set(work.map(\.repo)).count
        return "\(work.count) " + tr("open in ", "terbuka di ") + counted(projects, "project", "proyek")
    }

    var body: some View {
        HomeCard(section: .work, symbol: Section.work.symbol, title: Section.work.title,
                 background: Theme.blue.opacity(0.14), symbolColor: Theme.blue, titleColor: Theme.ink) {
            VStack(alignment: .leading, spacing: 12) {
                Text(summary)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
                HStack(spacing: 10) {
                    if state.openWork.isEmpty {
                        StatBox(count: state.activeFolders.count,
                                label: tr("in progress", "sedang dikerjakan"), tint: Theme.blue)
                    } else {
                        ForEach(Array(boxes.enumerated()), id: \.offset) { _, box in
                            StatBox(count: box.count, label: box.label, tint: box.tint)
                        }
                    }
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

struct GitHomeCard: View {
    @Environment(AppState.self) private var state

    private var changedCount: Int {
        state.work?.items.filter { ($0.uncommittedFiles ?? 0) > 0 }.count ?? 0
    }

    var body: some View {
        HomeCard(section: .git, symbol: Section.git.symbol, title: Section.git.title,
                 background: Theme.red.opacity(0.12), symbolColor: Theme.red, titleColor: Theme.ink) {
            VStack(alignment: .leading, spacing: 12) {
                Text(counted(state.gitRepos.count, "project", "proyek"))
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.dim)
                    .lineLimit(1)
                HStack(spacing: 10) {
                    StatBox(count: changedCount, label: tr("with changes", "ada perubahan"), tint: Theme.red)
                    if state.showsPullRequests, let requests = state.ownPullRequests {
                        StatBox(count: requests.filter { $0.stage != .merged }.count, label: tr("pull requests", "pull request"), tint: Theme.red)
                    }
                }
            }
            .padding(.top, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
