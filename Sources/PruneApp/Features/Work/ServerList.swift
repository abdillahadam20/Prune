import AppKit
import PruneCore
import SwiftUI

/// Dev servers that go on in the background, often long after the work that started them.
struct ServerList: View {
    @Environment(AppState.self) private var state
    let servers: [(server: RunningServer, item: WorkItem)]
    @State private var asking: RunningServer?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Running servers", "Server yang jalan"), remark: counted(servers.count, "server", "server"),
                        note: tr("Started from a project and still open on a port. Stop the ones you no longer use to get their memory back.",
                                 "Dinyalakan dari sebuah proyek dan masih membuka port. Hentikan yang tidak dipakai lagi supaya memorinya kembali."),
                        refresh: .init(isRunning: state.isScanningWork) { Task { await state.checkWork() } })
            ForEach(servers, id: \.server.id) { server, item in
                row(server, item)
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
        .sheet(item: $asking) { server in StopQuestion(server: server) { Task { await state.stop(server) } } }
    }

    private func row(_ server: RunningServer, _ item: WorkItem) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "network").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.violet)
                .frame(width: 32, height: 32).background(Theme.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("\(server.title) on \(server.portText)", "\(server.title) di \(server.portText)")).font(.system(size: 15, weight: .medium)).monospacedDigit().foregroundStyle(Theme.ink)
                Text(([item.repo.lastPathComponent] + (item.worktree.isMain ? [] : [item.displayName]) + [server.origin].compactMap { $0 }).joined(separator: ", "))
                    .font(.system(size: 12.5)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
                if server.isTunnel {
                    Text(tr("Makes a port of this Mac reachable from the internet", "Membuat port di Mac ini bisa dibuka dari internet"))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.amber).fixedSize(horizontal: false, vertical: true)
                }
                if let problem = state.serverProblems[server.id] {
                    Text(problem).font(.system(size: 12.5)).foregroundStyle(Theme.amber).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(tr("started ", "dinyalakan ") + ago(server.startedAt)).font(.system(size: 13)).foregroundStyle(Theme.dim).lineLimit(1)
            Text(ByteFormat.appMemory(server.memory)).font(.system(size: 13)).monospacedDigit().foregroundStyle(Theme.dim).frame(width: 62, alignment: .trailing)
            if let page = server.page { button(tr("Open", "Buka"), tr("Open \(page.absoluteString) in the browser", "Buka \(page.absoluteString) di browser")) { NSWorkspace.shared.open(page) } }
            if state.stoppingServers.contains(server.id) {
                ProgressView().controlSize(.small).frame(width: 74)
            } else {
                button(tr("Stop…", "Hentikan…"), tr("Stop the server on \(server.portText)", "Hentikan server di \(server.portText)")) { asking = server }
            }
        }
        .padding(.vertical, 10)
        .help(NSString(string: server.folder).abbreviatingWithTildeInPath)
    }

    private func button(_ title: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.ink).fixedSize()
                .padding(.horizontal, 12).frame(height: 30)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(label).accessibilityLabel(label)
    }
}

struct StopQuestion: View {
    let server: RunningServer
    let onStop: () -> Void

    var body: some View {
        AskDialog(symbol: "stop.circle", title: tr("Stop the server on \(server.portText)?", "Hentikan server di \(server.portText)?"),
                  action: tr("Stop server", "Hentikan server"), onAction: onStop) {
            VStack(alignment: .leading, spacing: 12) {
                Text(tr("\(server.title) is asked to stop and gets the time to finish what it is doing. The page stops working until you start it again. No files are deleted.",
                        "\(server.title) diminta berhenti baik-baik, jadi masih sempat menyelesaikan kerjanya. Halamannya tidak bisa dibuka sampai kamu nyalakan lagi. Tidak ada file yang dihapus."))
                    .fixedSize(horizontal: false, vertical: true)
                Text(NSString(string: server.folder).abbreviatingWithTildeInPath).font(.system(size: 12.5)).foregroundStyle(Theme.ink)
                    .padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.paper, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

extension RunningServer {
    var title: String { kind ?? ProgramName.friendly(name) }
    var origin: String? {
        switch starter {
        case .claude: tr("run by Claude", "dijalankan Claude")
        case .terminal: tr("run from a terminal", "dijalankan dari terminal")
        case nil: nil
        }
    }
    var portText: String { "port " + ports.map(String.init).joined(separator: ", ") }
    var page: URL? { ports.first.flatMap { URL(string: "http://localhost:\($0)") } }
}
