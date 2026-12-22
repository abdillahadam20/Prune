import Foundation
import Observation
import PruneCore

/// What the Git screen shows. Kept apart from the views, so a half-written message survives a look at another screen.
@MainActor @Observable
final class GitState {
    enum Tab { case changes, history }
    enum Task { case commit, push, update }
    struct Draft: Equatable { var summary = "", body = "" }
    enum Notice: Equatable { case done(String), problem(String, details: String? = nil) }

    var tab = Tab.changes
    private(set) var repo: URL?
    /// The project's own folder or one of its tasks.
    private(set) var folder: URL?
    private(set) var copy: WorkingCopy?
    private(set) var isUnreadable = false
    private(set) var running: Task?
    var notice: Notice?
    /// The file and the commit shown at the right.
    var file: String?
    var commit: String?
    /// Goes up when the history has to be read again.
    private(set) var changes = 0

    private var drafts: [URL: Draft] = [:]
    /// Files the user flipped away from how they start.
    private var flipped: Set<String> = []

    var draft: Draft {
        get { folder.flatMap { drafts[$0] } ?? Draft() }
        set { if let folder { drafts[folder] = newValue } }
    }

    func open(repo: URL, folder: URL, tab: Tab? = nil, commit: String? = nil) {
        if folder != self.folder {
            copy = nil
            isUnreadable = false
            flipped = []
            file = nil
            notice = nil
        }
        self.repo = repo
        self.folder = folder
        self.commit = commit
        if let tab { self.tab = tab }
    }

    func isTicked(_ file: WorkDetails.ChangedFile) -> Bool { flipped.contains(file.path) == file.mayHoldSecrets }

    var ticked: [WorkDetails.ChangedFile] { copy?.files.filter(isTicked) ?? [] }

    func toggle(_ file: WorkDetails.ChangedFile) {
        if flipped.remove(file.path) == nil { flipped.insert(file.path) }
    }

    /// Ticks everything, or nothing when everything harmless is ticked already.
    func toggleAll() {
        let files = (copy?.files ?? []).filter { !$0.mayHoldSecrets }
        flipped = files.allSatisfy(isTicked) ? Set(files.map(\.path)) : flipped.subtracting(files.map(\.path))
    }

    func refresh() async {
        guard let folder, running == nil else { return }
        let read = await background { WorkingCopyScanner.read(folder) }
        guard folder == self.folder, running == nil else { return }
        if read?.head != copy?.head || read?.ahead != copy?.ahead || read?.behind != copy?.behind { changes += 1 }
        if read != copy { copy = read }
        isUnreadable = read == nil
        if file == nil || !(copy?.files.contains { $0.path == file } ?? false) { file = copy?.files.first?.path }
    }

    // MARK: Actions

    func commitTicked() async {
        guard let copy, let branch = copy.branch, let folder else { return }
        let (files, draft) = (ticked, draft)
        let done = tr("Committed to \(branch). It is only on this Mac until you push.", "Sudah di-commit ke \(branch). Baru ada di Mac ini sampai kamu push.")
        if await run(.commit, done, { GitWriter.commit(files, summary: draft.summary, body: draft.body, in: copy) }) {
            drafts[folder] = nil
            flipped = []
        }
    }

    func push() async {
        guard let copy, let branch = copy.branch, let remote = copy.remote else { return }
        await run(.push, tr("Pushed to \(remote)/\(branch).", "Sudah di-push ke \(remote)/\(branch).")) { GitWriter.push(copy) }
    }

    func update() async {
        guard let copy else { return }
        await run(.update, tr("Up to date with the server.", "Sudah sama dengan yang ada di server.")) { GitWriter.update(copy) }
    }

    @discardableResult
    private func run(_ task: Task, _ done: String, _ action: @escaping @Sendable () -> GitOutcome) async -> Bool {
        guard running == nil else { return false }
        let started = folder
        running = task
        notice = nil
        let outcome = await background(action)
        running = nil
        await refresh()
        changes += 1
        // The answer belongs to the folder it was asked for.
        if folder == started { notice = Self.notice(for: outcome, done: done) }
        return outcome == .done
    }

    private static func notice(for outcome: GitOutcome, done: String) -> Notice {
        switch outcome {
        case .done: .done(done)
        case .changedMeanwhile: .problem(tr("The project changed in the meantime, so nothing was done. Look again and retry.", "Proyeknya berubah di tengah jalan, jadi tidak ada yang dilakukan. Cek lagi lalu ulangi."))
        case .serverIsAhead: .problem(tr("Someone pushed to this branch before you. Get updates first, then push again.", "Ada yang push ke branch ini lebih dulu. Ambil pembaruan dulu, lalu push lagi."))
        case .diverged: .problem(tr("You and the server both have new commits. Join them in your git app, then come back.", "Kamu dan server sama-sama punya commit baru. Gabungkan dulu di aplikasi git kamu, lalu kembali ke sini."))
        case .failed(let words): .problem(tr("Git could not do this:", "Git tidak bisa melakukannya:"), details: String(words.suffix(1500)))
        }
    }

    private func background<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await _Concurrency.Task.detached(priority: .userInitiated, operation: work).value
    }
}
