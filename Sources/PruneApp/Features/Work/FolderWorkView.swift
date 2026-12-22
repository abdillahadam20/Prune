import AppKit
import PruneCore
import SwiftUI

/// Recently used folders on the Work screen. Only for looking and opening: see `FolderWork`.
struct FolderGroupView: View {
    @Environment(AppState.self) private var state
    let folders: [FolderWork]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: tr("Folders you worked on", "Folder yang kamu kerjakan"), remark: tr("last 30 days", "30 hari terakhir"))
            ForEach(folders, id: \.url) { folder in
                Button { state.open(folder) } label: {
                    TaskRow(symbol: folder.symbol, tint: Theme.blue, title: folder.name,
                            subtitle: folder.subtitle, shortSubtitle: folder.changed,
                            reasonSymbol: "doc", reason: (folder.latest.path as NSString).lastPathComponent,
                            size: ByteFormat.gigabytes(folder.bytes))
                }
                .buttonStyle(RowStyle())
                .help(folder.url.path)
                .contextMenu { Button(tr("Show in Finder", "Tampilkan di Finder"), action: folder.showInFinder) }
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

struct FolderDetailView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let folder: FolderWork

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 18) {
                    BackLink(title: tr("All work", "Semua pekerjaan")) { state.openedWork = nil }
                    DetailHeader(pill: tr("Worked on recently", "Baru dikerjakan"), symbol: folder.symbol, tint: Theme.blue,
                                 title: folder.name, subtitle: folder.subtitle,
                                 statement: counted(folder.files.count, "file", "file") + tr(" changed in the last 30 days.", " berubah dalam 30 hari terakhir."),
                                 advice: tr("Only you know when this is finished, so Prune never deletes anything here.",
                                            "Hanya kamu yang tahu kapan ini selesai, jadi Prune tidak pernah menghapus apa pun di sini."))
                }
                FactGrid {
                    Fact("folder", "Folder", (folder.url.path as NSString).abbreviatingWithTildeInPath)
                    Fact("internaldrive", tr("Size", "Ukuran"), ByteFormat.gigabytes(folder.bytes))
                    Fact("clock", tr("Last change", "Terakhir berubah"), ago(folder.latest.changedAt))
                }
                HStack(spacing: 12) {
                    ActionButton(title: tr("Show in Finder", "Tampilkan di Finder"), symbol: "folder", action: folder.showInFinder)
                    ActionButton(title: tr("Open latest file", "Buka file terakhir"), symbol: "doc") {
                        NSWorkspace.shared.open(folder.url.appendingPathComponent(folder.latest.path))
                    }
                }
                DetailList(title: tr("Changed recently", "Baru berubah"),
                           lines: folder.files.map { .init(text: $0.path, note: ago($0.changedAt)) })
            }
            .padding(.horizontal, layout.gutter)
            .padding(.top, 56)
            .padding(.bottom, 48)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension FolderWork {
    var name: String {
        isLoose ? tr("Loose files in \(url.lastPathComponent)", "File lepas di \(url.lastPathComponent)") : url.lastPathComponent
    }

    var symbol: String { isLoose ? "doc.on.doc" : "folder" }

    var subtitle: String {
        isLoose ? changed : url.deletingLastPathComponent().lastPathComponent + tr(", changed ", ", diubah ") + ago(latest.changedAt)
    }

    var changed: String { tr("Changed ", "Diubah ") + ago(latest.changedAt) }

    func showInFinder() { NSWorkspace.shared.open(url) }
}
