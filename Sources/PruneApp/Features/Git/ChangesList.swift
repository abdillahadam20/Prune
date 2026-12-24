import PruneCore
import SwiftUI

/// Files that changed since the last commit, and the form that commits the ticked ones.
struct ChangesList: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    private var git: GitState { state.git }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var content: some View {
        if let copy = git.copy {
            if copy.files.isEmpty {
                note(tr("Nothing changed since the last commit.", "Tidak ada yang berubah sejak commit terakhir."))
            } else {
                VStack(spacing: 0) {
                    tickAll(copy)
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(copy.files, id: \.path) { file in
                                ChangedFileRow(file: file, isTicked: git.isTicked(file), isSelected: git.file == file.path,
                                               tick: { git.toggle(file) }, open: { git.file = file.path })
                            }
                        }
                        .padding(.horizontal, layout.gutter - 12)
                        .padding(.vertical, 6)
                    }
                    Rectangle().fill(Theme.line).frame(height: 1)
                    CommitForm(copy: copy)
                }
            }
        } else if git.isUnreadable {
            note(tr("Git cannot read this folder.", "Git tidak bisa membaca folder ini."))
        } else {
            ProgressView().controlSize(.small).padding(.horizontal, layout.gutter)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).foregroundStyle(Theme.dim).padding(.horizontal, layout.gutter).padding(.top, 6)
    }

    private func tickAll(_ copy: WorkingCopy) -> some View {
        Button { git.toggleAll() } label: {
            HStack(spacing: 10) {
                CheckBox(isOn: git.ticked.count == copy.files.count)
                Text(tr("\(git.ticked.count) of \(counted(copy.files.count, "file", "file")) chosen", "\(git.ticked.count) dari \(copy.files.count) file dipilih"))
                    .font(.system(size: 13)).foregroundStyle(Theme.dim)
                Spacer()
            }
            .frame(height: 30).contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .disabled(git.running != nil)
        .padding(.horizontal, layout.gutter)
    }
}

private struct ChangedFileRow: View {
    let file: WorkDetails.ChangedFile
    let isTicked: Bool
    let isSelected: Bool
    let tick: () -> Void
    let open: () -> Void

    private var tint: Color {
        switch file.kind { case .added: Theme.green; case .changed: Theme.blue; case .deleted: Theme.red }
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: tick) { CheckBox(isOn: isTicked).padding(.horizontal, 12).frame(height: 38).contentShape(Rectangle()) }
                .buttonStyle(RowStyle())
                .accessibilityLabel(file.path)
                .accessibilityValue(isTicked ? tr("chosen", "dipilih") : tr("not chosen", "tidak dipilih"))
            Button(action: open) {
                HStack(spacing: 10) {
                    Text((file.path as NSString).lastPathComponent).font(.system(size: 13.5)).foregroundStyle(Theme.ink).lineLimit(1).layoutPriority(1)
                    Text((file.path as NSString).deletingLastPathComponent).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.head)
                    Spacer(minLength: 0)
                    if file.mayHoldSecrets {
                        Text(tr("may hold passwords", "mungkin berisi password")).font(.system(size: 12)).foregroundStyle(Theme.amber).fixedSize()
                    }
                    Text(file.kind.title).font(.system(size: 12, weight: .medium)).foregroundStyle(tint).fixedSize()
                }
                .padding(.trailing, 12).frame(height: 38).contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
        }
        .background(isSelected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 8))
        .help(file.path)
    }
}

private struct CommitForm: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    let copy: WorkingCopy

    private var git: GitState { state.git }

    /// Why a commit is not possible here, if so.
    private var obstacle: String? {
        if copy.isUnfinished { return tr("A merge or rebase is not finished. Finish it in your git app first.", "Ada merge atau rebase yang belum selesai. Selesaikan dulu di aplikasi git kamu.") }
        if copy.branch == nil { return tr("This folder is not on a branch, so a commit could get lost.", "Folder ini tidak berada di branch mana pun, jadi commit-nya bisa hilang.") }
        if copy.author == nil { return tr("Git does not know your name yet. Set user.name and user.email first.", "Git belum tahu namamu. Atur user.name dan user.email dulu.") }
        return nil
    }

    var body: some View {
        @Bindable var git = state.git
        VStack(alignment: .leading, spacing: 10) {
            if let obstacle {
                Text(obstacle).font(.system(size: 13)).foregroundStyle(Theme.amber)
            } else {
                if let program = state.work?.items.first(where: { $0.worktree.path == git.folder?.path })?.runningProgram {
                    let name = ProgramName.friendly(program)
                    Text(tr("\(name) is working in this folder, so files may still change.", "\(name) sedang bekerja di folder ini, jadi filenya mungkin masih berubah."))
                        .font(.system(size: 12.5)).foregroundStyle(Theme.amber)
                }
                field(tr("What did you change?", "Apa yang kamu ubah?"), text: $git.draft.summary).fontWeight(.medium)
                field(tr("Why? (optional)", "Kenapa? (boleh kosong)"), text: $git.draft.body, lines: 2...5)
                Button { Task { await git.commitTicked(); await state.scanWork() } } label: {
                    HStack(spacing: 8) {
                        if git.running == .commit { ProgressView().controlSize(.small) }
                        Text(label).lineLimit(1).truncationMode(.middle)
                    }
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(isReady ? .white : Theme.dim)
                    .padding(.horizontal, 12).frame(maxWidth: .infinity).frame(height: 40)
                    .background(isReady ? Theme.brand : Theme.selected, in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle(fadesWhenDisabled: false))
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(!isReady)
                Text(tr("Signed as ", "Atas nama ") + (copy.author ?? "")).font(.system(size: 12)).foregroundStyle(Theme.dim).lineLimit(1).truncationMode(.middle)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, layout.gutter).padding(.vertical, 16)
    }

    private var isReady: Bool {
        git.running == nil && !git.ticked.isEmpty && !git.draft.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var label: String {
        let files = counted(git.ticked.count, "file", "file")
        return tr("Commit \(files) to \(copy.branch ?? "")", "Commit \(files) ke \(copy.branch ?? "")")
    }

    private func field(_ prompt: String, text: Binding<String>, lines: ClosedRange<Int> = 1...1) -> some View {
        TextField("", text: text, axis: lines.upperBound > 1 ? .vertical : .horizontal)
            .lineLimit(lines)
            .textFieldStyle(.plain).font(.system(size: 13.5)).foregroundStyle(Theme.ink)
            .accessibilityLabel(prompt)
            // macOS draws its own hint as dark as typed text.
            .background(alignment: .topLeading) {
                if text.wrappedValue.isEmpty { Text(prompt).font(.system(size: 13.5)).fontWeight(.regular).foregroundStyle(Theme.faint).allowsHitTesting(false) }
            }
            .padding(.horizontal, 11).padding(.vertical, 9)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
            .disabled(git.running != nil)
    }
}

/// One changed file against the last commit.
struct ChangedFileView: View {
    @Environment(AppState.self) private var state
    let folder: URL
    let file: WorkDetails.ChangedFile
    @State private var modified: Date?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text(file.path).font(.system(size: 15, weight: .semibold)).foregroundStyle(Theme.ink)
                DiffView(emptyNote: tr("No text to show.", "Tidak ada teks yang bisa ditampilkan.")) { [folder, file] in WorkingCopyScanner.diff(of: file, in: folder) }
                    .id(modified)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 28).padding(.top, 30).padding(.bottom, 40)
        }
        // Draws again when the file is saved elsewhere.
        .task(id: file) {
            while !Task.isCancelled {
                modified = (try? FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent(file.path).path))?[.modificationDate] as? Date
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
