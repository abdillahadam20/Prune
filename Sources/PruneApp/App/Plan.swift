import AppKit
import Foundation
import PruneCore

/// One ticked row: what the button will act on.
struct PlanItem: Identifiable, Equatable {
    enum Target: Equatable {
        case worktree(WorkItem)
        case cache(CacheKind)
        case app(OpenApp)
        case uninstall(InstalledApp)
    }

    let target: Target
    /// Disk space, or memory for an app.
    let bytes: Int64

    var isApp: Bool { if case .app = target { true } else { false } }
    var isWorktree: Bool { if case .worktree = target { true } else { false } }
    var isCache: Bool { if case .cache = target { true } else { false } }
    var isUninstall: Bool { if case .uninstall = target { true } else { false } }
    /// Cleaning is safe and starts ticked; everything else is the user's own choice.
    var startsTicked: Bool { isWorktree || isCache }
    var size: String { isApp ? ByteFormat.appMemory(bytes) : ByteFormat.gigabytes(bytes) }

    var id: String {
        switch target {
        case .worktree(let item): "worktree:" + item.worktree.path
        case .cache(let kind): "cache:" + kind.rawValue
        case .app(let app): "app:\(app.pid)"
        case .uninstall(let app): "uninstall:" + app.url.path
        }
    }

    var name: String {
        switch target {
        case .worktree(let item): item.displayName
        case .cache(let kind): kind.name
        case .app(let app): app.name
        case .uninstall(let app): app.name
        }
    }
}

struct PlanResult: Identifiable {
    let item: PlanItem
    let outcome: ActionOutcome
    var id: String { item.id }

    var freed: Int64 {
        if case .done(let freed, _) = outcome { freed } else { 0 }
    }

    var freedSize: String { item.isApp ? ByteFormat.appMemory(freed) : ByteFormat.gigabytes(freed) }

    /// Set only when something needs saying.
    var remark: String? {
        switch outcome {
        case .done(_, let note): note
        case .skipped(let reason): "dilewati, " + reason
        case .failed(let reason): "gagal, " + reason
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

extension [PlanItem] {
    var total: Int64 { reduce(0) { $0 + $1.bytes } }
}
