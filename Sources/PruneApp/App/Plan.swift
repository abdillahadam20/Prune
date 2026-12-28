import AppKit
import Foundation
import PruneCore

/// One ticked row: what the button will act on.
struct PlanItem: Identifiable, Equatable {
    enum Target: Equatable {
        case worktree(WorkItem)
        /// Not finished: the user picks it, and chooses between the Trash and deleting for good.
        case task(WorkItem)
        case folder(FolderWork)
        /// Ticked by hand while looking through a folder.
        case file(FolderEntry)
        case cache(CacheKind)
        case docker(DockerPart)
        /// A container, volume or image picked by hand.
        case dockerThing(DockerThing)
        case app(OpenApp)
        case uninstall(InstalledApp)
    }

    let target: Target
    /// Disk space, or memory for an app.
    let bytes: Int64

    /// The same as another file that was there when it was ticked.
    var isCopy: Bool { if case .file(let entry) = target { entry.twin != nil } else { false } }
    var isFile: Bool { if case .file = target { true } else { false } }
    var isApp: Bool { if case .app = target { true } else { false } }
    var isWorktree: Bool { if case .worktree = target { true } else { false } }
    var isCache: Bool { if case .cache = target { true } else { false } }
    var isDocker: Bool { if case .docker = target { true } else { false } }
    var dockerThing: DockerThing? { if case .dockerThing(let thing) = target { thing } else { nil } }
    var isUninstall: Bool { if case .uninstall = target { true } else { false } }
    /// Gone for good, unlike other apps, which go to the Trash.
    var isDeletedByHomebrew: Bool { if case .uninstall(let app) = target { app.isDeletedByHomebrew } else { false } }
    var quitsFirst: Bool { if case .uninstall(let app) = target { app.isRunning } else { false } }
    var asksPassword: Bool { if case .uninstall(let app) = target { app.asksPassword } else { false } }
    var isCleanup: Bool { isWorktree || isCache || isDocker }
    var isOwnWork: Bool {
        switch target {
        case .task, .folder, .file: true
        default: false
        }
    }
    /// Cleaning is safe and starts ticked; everything else is the user's own choice.
    /// So are old images: Docker cannot tell whether someone still wants one.
    /// A folder that is gone may be in the Trash, and needs git's record when it is put back.
    var startsTicked: Bool {
        if case .worktree(let item) = target { return item.state != .missing }
        return isCache || target == .docker(.buildCache)
    }
    var size: String { isApp ? ByteFormat.appMemory(bytes) : ByteFormat.gigabytes(bytes) }

    var id: String {
        switch target {
        case .worktree(let item): "worktree:" + item.worktree.path
        case .task(let item): "task:" + item.worktree.path
        case .folder(let folder): (folder.isLoose ? "loose:" : "folder:") + folder.url.path
        case .file(let entry): "file:" + entry.id
        case .cache(let kind): "cache:" + kind.rawValue
        case .docker(let part): "docker:" + part.rawValue
        case .dockerThing(let thing): "docker-\(thing.kind):" + thing.id
        case .app(let app): "app:\(app.pid)"
        case .uninstall(let app): "uninstall:" + app.url.path
        }
    }

    var name: String {
        switch target {
        case .worktree(let item), .task(let item): item.displayName
        case .folder(let folder): folder.name
        case .file(let entry): entry.name
        case .cache(let kind): kind.name
        case .docker(let part): part.name
        case .dockerThing(let thing): thing.title
        case .app(let app): app.name
        case .uninstall(let app): app.name
        }
    }
}

struct PlanResult: Identifiable {
    let item: PlanItem
    let outcome: ActionOutcome
    let isInTrash: Bool
    var id: String { item.id }

    var freed: Int64 {
        if case .done(let freed, _) = outcome { freed } else { 0 }
    }

    var freedSize: String { item.isApp ? ByteFormat.appMemory(freed) : ByteFormat.gigabytes(freed) }

    /// Set only when something needs saying.
    var remark: String? {
        switch outcome {
        case .done(_, let note): note?.text
        case .skipped(let reason): tr("skipped, ", "dilewati, ") + reason.text
        case .failed(let reason): tr("failed, ", "gagal, ") + reason.text
        }
    }
}

enum OpenApps {
    /// Names an open app may use for its cache folder: "com.google.chrome", "google chrome", "google".
    @MainActor static func names() -> Set<String> {
        var names: Set<String> = []
        for app in NSWorkspace.shared.runningApplications {
            if let name = app.localizedName { names.insert(name.lowercased()) }
            guard let id = app.bundleIdentifier?.lowercased() else { continue }
            names.insert(id)
            let parts = id.split(separator: ".")
            if parts.count >= 3, parts[1] != "apple" { names.insert(String(parts[1])) }
        }
        return names
    }
}

extension DockerThing {
    /// A volume nobody named has 64 letters and numbers for a name.
    var title: String {
        if kind == .volume, name.count == 64 { return tr("Volume without a name, ", "Volume tanpa nama, ") + name.prefix(8) }
        return name.isEmpty ? tr("Without a name", "Tanpa nama") : name
    }
}

extension [PlanItem] {
    var total: Int64 { reduce(0) { $0 + $1.bytes } }
}

private extension ActionOutcome.Note {
    var text: String {
        switch self {
        case .branchKept: tr("branch kept", "branch disimpan")
        case .foldersKept(let count): counted(count, "folder", "folder") + tr(" skipped", " dilewati")
        case .leftoversKept(let count): counted(count, "file", "sisa file") + tr(" left behind", " tertinggal")
        case .helpersRunning(let count): tr("closed, but \(counted(count, "part", "bagian")) of it still \(count == 1 ? "runs" : "run") in the background, so that memory is still in use",
                                            "sudah ditutup, tapi \(count) bagiannya masih jalan di belakang, jadi memorinya masih dipakai")
        case .homebrewUnfinished(let command): tr("the app is gone, but Homebrew did not finish. In the Terminal: ", "app-nya sudah terhapus, tapi Homebrew belum selesai. Di Terminal: ") + command
        case .insideDocker: tr("free inside Docker, your Mac gets it back within minutes", "sudah kosong di Docker, ruangnya kembali ke Mac dalam beberapa menit")
        }
    }
}

extension ActionOutcome.Reason {
    var text: String {
        switch self {
        case .alreadyGone: tr("it is already gone", "sudah tidak ada")
        case .changedSinceScan: tr("it changed since the scan", "berubah sejak dipindai")
        case .inUseOrEmpty: tr("in use or already empty", "sedang dipakai atau sudah kosong")
        case .alreadyClosed: tr("already closed", "sudah tertutup")
        case .offLimits: tr("Prune cannot do this", "tidak bisa dilakukan Prune")
        case .programRunning: tr("a program is running in it", "ada program berjalan di dalamnya")
        case .stillOpen: tr("still open, it may be waiting for your answer", "masih terbuka, mungkin menunggu jawaban kamu")
        case .stillRunning: tr("another program still uses a part of it", "masih ada bagiannya yang dipakai program lain")
        case .usedBy(let program): tr("\(program) is using it. Close \(program), then try again", "sedang dipakai \(program). Tutup dulu \(program), lalu coba lagi")
        case .gitRefused: tr("git refused to delete it", "git menolak menghapusnya")
        case .notPermitted: tr("macOS did not allow it, nothing changed", "macOS tidak mengizinkan, tidak ada yang diubah")
        case .homebrewRefused(let command): tr("Homebrew could not do it. In the Terminal: ", "Homebrew tidak bisa melakukannya. Di Terminal: ") + command
        case .cancelled: tr("you cancelled, nothing changed", "kamu batalkan, tidak ada yang diubah")
        case .finderNotAllowed: tr("allow Prune to use Finder in System Settings, Privacy & Security, Automation", "izinkan Prune memakai Finder di Pengaturan Sistem, Privasi & Keamanan, Otomatisasi")
        case .twinGone: tr("the other copy is gone or changed, so this one stays", "kembarannya sudah tidak ada atau berubah, jadi yang ini disimpan")
        case .dockerClosed: tr("Docker is not running", "Docker sedang tidak jalan")
        case .dockerRefused: tr("Docker kept it, maybe because it is in use", "Docker tidak menghapusnya, mungkin karena sedang dipakai")
        case .startedAgain: tr("another program started it again. Stop it where it was started, such as the terminal or Claude", "dinyalakan lagi oleh program lain. Hentikan dari tempat menyalakannya, misalnya terminal atau Claude")
        case .notResponding: tr("the app does not respond", "app tidak merespons")
        }
    }
}
