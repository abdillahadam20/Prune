import AppKit
import PruneCore
import SwiftUI

/// The whole message of one commit and the files it changed.
struct CommitDetailView: View {
    let repo: URL
    let hash: String
    /// The project's branches, for the colour each has in the history.
    let lines: [BranchLine]
    @Environment(AppState.self) private var state
    @State private var details: CommitDetails?
    @State private var isUnreadable = false
    @State private var opened: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let details {
                    message(details)
                    files(details)
                } else if isUnreadable {
                    Text(tr("Git cannot read this commit.", "Git tidak bisa membaca commit ini.")).foregroundStyle(Theme.dim)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            let (repo, hash) = (repo, hash)
            let read = await Task.detached(priority: .userInitiated) { HistoryScanner.details(of: hash, in: repo) }.value
            details = read
            // One look at the first change says more than a list of names.
            opened = read?.files.first { $0.added != nil }?.path
            isUnreadable = read == nil
        }
    }

    private func message(_ details: CommitDetails) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(details.subject).font(.system(size: 19, weight: .bold)).foregroundStyle(Theme.ink)
            HStack(spacing: 10) {
                Avatar(name: details.author)
                Text(details.author + ", " + details.date.formatted(Date.FormatStyle(date: .long, time: .shortened, locale: Locale(identifier: tr("en_GB", "id_ID")))))
                    .font(.system(size: 13)).foregroundStyle(Theme.dim)
            }
            .padding(.top, 12)
            branches(details).padding(.top, 12)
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

    /// The branch the commit is on: the one being looked at first, then the one you are on.
    @ViewBuilder private func branches(_ details: CommitDetails) -> some View {
        let looked: String? = if case .branch(let name) = state.git.scope { name } else { nil }
        let wanted = [looked, state.git.copy?.branch].compactMap { $0 }.first(where: details.branches.contains)
        if let name = wanted ?? details.branches.first {
            let color = lines.first { $0.id == name }.map(state.color) ?? Theme.dim
            let others = details.branches.filter { $0 != name }
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "arrow.triangle.branch").font(.system(size: 11, weight: .semibold))
                    Text(name).font(.system(size: 13, weight: .semibold))
                }
                .foregroundStyle(color)
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                .accessibilityElement(children: .ignore).accessibilityLabel("Branch: " + name)
                if !others.isEmpty {
                    Text(others.count == 1 ? tr("Also on ", "Juga ada di ") + others[0] : tr("Also on \(others.count) other branches", "Juga ada di \(others.count) branch lain"))
                        .font(.system(size: 12)).foregroundStyle(Theme.dim).help(others.joined(separator: "\n"))
                }
            }
        }
    }

    /// How much was added and removed, as numbers and as a bar.
    private func summary(_ details: CommitDetails) -> some View {
        let added = details.files.reduce(0) { $0 + ($1.added ?? 0) }, removed = details.files.reduce(0) { $0 + ($1.removed ?? 0) }
        return HStack(spacing: 12) {
            Text(counted(details.files.count, "file", "file") + (details.isMerge ? tr(" brought in", " dibawa masuk") : "")).foregroundStyle(Theme.ink)
            if added > 0 { Text("+\(added)").foregroundStyle(Theme.green) }
            if removed > 0 { Text("−\(removed)").foregroundStyle(Theme.red) }
            if added + removed > 0 {
                GeometryReader { box in
                    let gap: CGFloat = added > 0 && removed > 0 ? 3 : 0
                    HStack(spacing: gap) {
                        if added > 0 { Capsule().fill(Theme.green).frame(width: max((box.size.width - gap) * CGFloat(added) / CGFloat(added + removed), 4)) }
                        if removed > 0 { Capsule().fill(Theme.red) }
                    }
                }
                .frame(height: 7).accessibilityHidden(true)
            }
        }
        .font(.system(size: 13, weight: .semibold)).lineLimit(1)
    }

    private func files(_ details: CommitDetails) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            summary(details).padding(.bottom, 14)
            Rectangle().fill(Theme.line).frame(height: 1)
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(details.files, id: \.path) { file in
                    FileRow(file: file, isOpen: opened == file.path) { opened = opened == file.path ? nil : file.path }
                    if opened == file.path { DiffView(emptyNote: file.added == nil ? tr("Not a text file.", "Bukan file teks.") : tr("No text changed.", "Tidak ada teks yang berubah."), read: { [repo, hash] in
                            (file.added ?? 0) + (file.removed ?? 0) > HistoryScanner.largestDiff ? nil : HistoryScanner.diff(of: file, commit: hash, in: repo) ?? []
                        }, atFirst: 14)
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

    private var name: String { (file.path as NSString).lastPathComponent }
    private var folder: String { (file.path as NSString).deletingLastPathComponent }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Theme.faint)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                Text(name).font(.system(size: 13, weight: isOpen ? .semibold : .medium)).foregroundStyle(Theme.ink)
                    .lineLimit(1).truncationMode(.middle).layoutPriority(1)
                Text(folder).font(.system(size: 12, weight: .regular)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.head)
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
