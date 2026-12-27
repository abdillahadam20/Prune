import AppKit
import PruneCore
import SwiftUI

/// What is inside a row of the Clean screen. Only to look at: part of a cache cannot be missed on its own.
struct CleanContentsView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let item: PlanItem
    @State private var entries: [CacheEntry]?
    @State private var docker: DockerContents?
    @State private var isRead = false

    private var kind: CacheKind? { if case .cache(let kind) = item.target { kind } else { nil } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                BackLink(title: tr("Clean", "Bersihkan")) { state.openedClean = nil }
                header
                if !isRead {
                    ProgressView().controlSize(.small)
                } else if let entries {
                    list(tr("Inside", "Isinya"), entries.map { Row(name: Self.appName($0.name) ?? $0.name, detail: Self.appName($0.name) == nil ? "" : $0.name, bytes: $0.bytes) })
                } else if let docker {
                    dockerLists(docker)
                } else {
                    Text(tr("Docker is not running", "Docker sedang tidak jalan")).foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, layout.gutter).padding(.top, 30).padding(.bottom, 48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: item.id) {
            let openApps = OpenApps.names()
            if let kind {
                entries = await Task.detached(priority: .userInitiated) { await CacheContentsScanner.scan(kind, openApps: openApps) }.value
            } else {
                docker = await Task.detached(priority: .userInitiated) { DockerScanner.contents() }.value
            }
            isRead = true
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(kind == nil ? "Docker" : item.name).font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.ink)
            Text(note).font(.system(size: 15)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
            if let kind {
                ActionButton(title: tr("Show in Finder", "Tampilkan di Finder"), symbol: "folder") {
                    NSWorkspace.shared.open(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(kind.path))
                }
                .padding(.top, 4)
            }
        }
    }

    private var note: String {
        guard let kind else {
            return tr("Clean only takes the build cache and images without a name. The rest is here to look at.",
                      "Yang dibersihkan hanya cache build dan image tanpa nama. Sisanya hanya untuk dilihat.")
        }
        return "\(item.size), ~/\(kind.path). " + (kind == .apps
            ? tr("Files of open apps are not in this list.", "File milik app yang sedang terbuka tidak ada di daftar ini.")
            : tr("It is made again when needed.", "Dibuat lagi saat dibutuhkan."))
    }

    @ViewBuilder private func dockerLists(_ docker: DockerContents) -> some View {
        list(tr("Build cache", "Cache build"), docker.builds.map { entry in
            row(entry, entry.name, entry.isInUse ? tr("in use", "sedang dipakai") : entry.canGo ? tr("can go", "bisa dibersihkan") : tr("shared with an image", "dipakai bersama image"))
        })
        list(tr("Images", "Image"), docker.images.map { entry in
            row(entry, entry.name.isEmpty ? tr("Without a name", "Tanpa nama") : entry.name,
                entry.isInUse ? tr("used by a container", "dipakai container") : entry.canGo ? tr("can go", "bisa dibersihkan") : tr("not used now", "sedang tidak dipakai"))
        })
        list(tr("Containers", "Container"), docker.containers.map { row($0, $0.name, "") })
        list(tr("Volumes", "Volume"), docker.volumes.map { entry in
            row(entry, entry.name, entry.isInUse ? tr("used by a container", "dipakai container") : tr("no container uses it, but it may hold your data", "tidak dipakai container, tapi bisa berisi datamu"))
        })
    }

    private struct Row {
        var name: String
        var detail: String
        var bytes: Int64?
    }

    private func row(_ entry: DockerContents.Entry, _ name: String, _ remark: String) -> Row {
        Row(name: name, detail: [entry.detail, remark].filter { !$0.isEmpty }.joined(separator: ", "), bytes: entry.bytes)
    }

    /// The biggest hundred. A cache can hold thousands.
    private func list(_ title: String, _ rows: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            let total = rows.reduce(0) { $0 + ($1.bytes ?? 0) }
            GroupHeader(title: title, remark: "\(counted(rows.count, "item", "item")), \(ByteFormat.gigabytes(total))")
            if rows.isEmpty { Text(tr("Nothing here", "Kosong")).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 14) }
            LazyVStack(spacing: 0) {
                ForEach(Array(rows.prefix(100).enumerated()), id: \.offset) { _, row in
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.name).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Theme.ink)
                            if !row.detail.isEmpty { Text(row.detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim) }
                        }
                        .lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 12)
                        Text(row.bytes.map(ByteFormat.gigabytes) ?? "?").font(.system(size: 14.5)).monospacedDigit().foregroundStyle(Theme.ink)
                    }
                    .padding(.vertical, 10)
                    .accessibilityElement(children: .combine)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
            if rows.count > 100 {
                Text(tr("and \(rows.count - 100) smaller ones", "dan \(rows.count - 100) lagi yang lebih kecil")).font(.system(size: 13)).foregroundStyle(Theme.dim).padding(.top, 12)
            }
        }
    }

    /// "com.google.Chrome" says little; the app that made it says more.
    private static func appName(_ folder: String) -> String? {
        guard folder.contains("."), let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: folder) else { return nil }
        return app.deletingPathExtension().lastPathComponent
    }
}
