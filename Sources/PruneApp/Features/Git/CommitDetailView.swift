import AppKit
import PruneCore
import SwiftUI

/// The whole message of one commit and the files it changed.
struct CommitDetailView: View {
    let repo: URL
    let hash: String
    @State private var details: CommitDetails?
    @State private var isUnreadable = false
    @State private var opened: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if let details {
                    message(details)
                    files(details)
                } else if isUnreadable {
                    Text(tr("Git cannot read this commit.", "Git tidak bisa membaca commit ini.")).foregroundStyle(Theme.dim)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 62)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            let (repo, hash) = (repo, hash)
            let read = await Task.detached(priority: .userInitiated) { HistoryScanner.details(of: hash, in: repo) }.value
            details = read
            isUnreadable = read == nil
        }
    }

    private func message(_ details: CommitDetails) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(details.subject).font(.system(size: 19, weight: .bold)).foregroundStyle(Theme.ink)
            Text(details.author + ", " + details.date.formatted(Date.FormatStyle(date: .long, time: .shortened, locale: Locale(identifier: tr("en_GB", "id_ID")))))
                .font(.system(size: 13)).foregroundStyle(Theme.dim).padding(.top, 8)
            if !details.body.isEmpty {
                Text(details.body).font(.system(size: 14)).lineSpacing(3).foregroundStyle(Theme.ink).padding(.top, 16)
            }
            HStack(spacing: 8) {
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(details.hash, forType: .string)
                } label: {
                    Label(String(details.hash.prefix(7)), systemImage: "doc.on.doc")
                }
                .help(tr("Copy the commit's full number", "Salin nomor lengkap commit"))
                if let page = details.page {
                    Button { NSWorkspace.shared.open(page) } label: {
                        Label(tr("Open on ", "Buka di ") + (page.host()?.contains("gitlab") == true ? "GitLab" : "GitHub"), systemImage: "arrow.up.right")
                    }
                }
            }
            .buttonStyle(QuietButtonStyle())
            .padding(.top, 18)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func files(_ details: CommitDetails) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: details.isMerge ? tr("Brought in by this merge", "Dibawa masuk oleh merge ini") : tr("Changed files", "File yang berubah"),
                        remark: "\(details.files.count)")
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(details.files, id: \.path) { file in
                    FileRow(file: file, isOpen: opened == file.path) { opened = opened == file.path ? nil : file.path }
                    if opened == file.path { DiffView(emptyNote: file.added == nil ? tr("Not a text file.", "Bukan file teks.") : tr("No text changed.", "Tidak ada teks yang berubah.")) { [repo, hash] in
                            (file.added ?? 0) + (file.removed ?? 0) > HistoryScanner.largestDiff ? nil : HistoryScanner.diff(of: file, commit: hash, in: repo) ?? []
                        }
                        .padding(.bottom, 12) }
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
        }
    }
}

private struct FileRow: View {
    let file: CommitDetails.File
    let isOpen: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                Text(file.path).font(.system(size: 13)).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.head)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let added = file.added, let removed = file.removed {
                    if added > 0 { Text("+\(added)").foregroundStyle(Theme.green) }
                    if removed > 0 { Text("−\(removed)").foregroundStyle(Theme.red) }
                }
            }
            .font(.system(size: 12.5, weight: .medium))
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(file.oldPath.map { $0 + " → " + file.path } ?? file.path)
    }
}
