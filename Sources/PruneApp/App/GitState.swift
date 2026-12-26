import Foundation
import Observation
import PruneCore

/// What the Git screen shows. Kept apart from the views, so a half-written message survives a look at another screen.
@MainActor @Observable
final class GitState {
    enum Tab { case changes, history }
    /// Which commits the history shows.
    enum Scope: Hashable { case current, branch(String), all }
    enum Task { case commit, push, update, branch }
    struct Draft: Equatable { var summary = "", body = "" }
    enum Notice: Equatable { case done(String), signIn(SignIn), problem(String, details: String? = nil) }

    var tab = Tab.changes
    private(set) var repo: URL?
    /// The project's own folder or one of its tasks.
    private(set) var folder: URL?
    private(set) var copy: WorkingCopy?
    /// What the folder can be switched to. Empty when git cannot say.
    private(set) var branches: [Branch] = []
    private(set) var isUnreadable = false
    private(set) var running: Task?
    var notice: Notice?
    /// The file and the commit shown at the right.
    var file: String?
    var commit: String?
    private(set) var scope = Scope.current
    /// Asked before every push, from the card and from the history.
    var isConfirmingPush = false
    /// Goes up when the history has to be read again.
    private(set) var changes = 0

    private var drafts: [URL: Draft] = [:]
    /// Files the user flipped away from how they start.
    private var flipped: Set<String> = []

    var hasDraft: Bool { drafts.values.contains { $0 != Draft() } }
    var draft: Draft {
        get { folder.flatMap { drafts[$0] } ?? Draft() }
        set { if let folder { drafts[folder] = newValue } }
    }

    func open(repo: URL, folder: URL, tab: Tab? = nil, commit: String? = nil) {
        if folder != self.folder {
            copy = nil
            branches = []
            isUnreadable = false
            flipped = []
            file = nil
            notice = nil
        }
        self.repo = repo
        self.folder = folder
        self.commit = commit
        scope = .current
        if let tab { self.tab = tab }
    }

    /// The newest commit is picked again, unless one is named.
    func show(_ scope: Scope, commit: String? = nil) {
        self.scope = scope
        self.commit = commit
        tab = .history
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
        // The branches come from the same folder in the same trip, so both look at one moment.
        let read = await background { (WorkingCopyScanner.read(folder), BranchScanner.branches(in: folder)) }
        guard folder == self.folder, running == nil else { return }
        let current = read.0
        if current?.head != copy?.head || current?.ahead != copy?.ahead || current?.behind != copy?.behind { changes += 1 }
        if current != copy { copy = current }
        let list = read.1 ?? []
        if list != branches { branches = list }
        isUnreadable = current == nil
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

    /// Open work comes along. Git refuses when it is in the way, and that refusal is the answer.
    func switchTo(_ branch: Branch) async {
        guard let copy else { return }
        let moved = tr("Switched to \(branch.name).", "Sudah pindah ke \(branch.name).")
            + (copy.files.isEmpty ? "" : tr(" Your uncommitted changes came along.", " Perubahan yang belum di-commit ikut pindah."))
        await run(.branch, moved) { GitWriter.switchTo(branch, in: copy) }
    }

    func create(_ text: String) async {
        let name = BranchScanner.name(from: text)
        guard !name.isEmpty else {
            notice = .problem(tr("Give the branch a name with letters or numbers.", "Beri nama branch dengan huruf atau angka."))
            return
        }
        guard let copy else { return }
        let done = tr("Created \(name) and switched to it. It is only on this Mac until you push.",
                      "Branch \(name) dibuat dan sedang dipakai. Baru ada di Mac ini sampai kamu push.")
        await run(.branch, done) { GitWriter.create(name, in: copy) }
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
        case .serverIsAhead: .problem(tr("Someone pushed to this branch before you. Pull first, then push again.", "Ada yang push ke branch ini lebih dulu. Pull dulu, lalu push lagi."))
        case .diverged: .problem(tr("You and the server both have new commits. Join them in your git app, then come back.", "Kamu dan server sama-sama punya commit baru. Gabungkan dulu di aplikasi git kamu, lalu kembali ke sini."))
        case .wouldLoseCommits: .problem(tr("This folder has commits that are on no branch. Create a branch first to keep them.", "Folder ini punya commit yang belum ada di branch mana pun. Buat branch dulu supaya tidak hilang."))
        case .notSignedIn(let signIn): .signIn(signIn)
        case .offline: .problem(tr("No connection to the server. Check your internet, then try again.", "Tidak ada koneksi ke server. Cek internet kamu, lalu coba lagi."))
        case .failed(let words): .problem(tr("Git could not do this:", "Git tidak bisa melakukannya:"), details: String(words.suffix(1500)))
        }
    }

    private func background<Value: Sendable>(_ work: @escaping @Sendable () -> Value) async -> Value {
        await _Concurrency.Task.detached(priority: .userInitiated, operation: work).value
    }
}
