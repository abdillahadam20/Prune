import AppKit
import Foundation
import PruneCore

/// One ticked row: what the button will act on.
struct PlanItem: Identifiable, Equatable {
    enum Target: Equatable {
        case worktree(WorkItem)
        case cache(CacheKind)
    }

    let target: Target
    let bytes: Int64

    var id: String {
        switch target {
        case .worktree(let item): "worktree:" + item.worktree.path
        case .cache(let kind): "cache:" + kind.rawValue
        }
    }

    var name: String {
        switch target {
        case .worktree(let item): item.displayName
        case .cache(let kind): kind.name
        }
    }
}

struct PlanResult: Identifiable {
    let item: PlanItem
    let outcome: CleanOutcome
    var id: String { item.id }

    var freed: Int64 {
        if case .done(let freed, _) = outcome { freed } else { 0 }
    }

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
