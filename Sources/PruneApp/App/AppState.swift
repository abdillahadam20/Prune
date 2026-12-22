import Foundation
import Observation
import PruneCore

enum Section: String, CaseIterable, Identifiable {
    case overview, work, clean, optimize, uninstall, diskMap
    var id: Self { self }

    var title: String {
        switch self {
        case .overview: "Ringkasan"
        case .work: "Pekerjaan"
        case .clean: "Bersihkan"
        case .optimize: "Optimalkan"
        case .uninstall: "Uninstall"
        case .diskMap: "Jelajah disk"
        }
    }

    var symbol: String {
        switch self {
        case .overview: "house"
        case .work: "arrow.triangle.branch"
        case .clean: "sparkles"
        case .optimize: "bolt"
        case .uninstall: "trash"
        case .diskMap: "square.split.2x2"
        }
    }
}

@MainActor
@Observable
final class AppState {
    /// `swift run PruneApp -section work` opens straight on one screen.
    var section: Section = Section(rawValue: UserDefaults.standard.string(forKey: "section") ?? "") ?? .overview

    /// Last finished worktree scan; nil until the first one completes.
    private(set) var work: WorkScan?
    private(set) var isScanningWork = false
    private(set) var workScannedAt: Date?

    /// Worktrees made for a task, without each repo's own folder.
    var openWork: [WorkItem] { work?.items.filter { !$0.worktree.isMain } ?? [] }

    /// Merged worktrees with nothing unsaved.
    var doneWork: [WorkItem] { openWork.filter { $0.category() == .done } }

    /// Sizes from the last scan; nil until the first one completes.
    private(set) var storage: StorageScan?

    var doneWorkSize: Int64 { doneWork.reduce(0) { $0 + (storage?.worktrees[$1.worktree.path] ?? 0) } }

    /// Everything on the Bersihkan screen: finished worktrees plus caches.
    var cleanable: Int64? { storage.map { doneWorkSize + $0.cacheTotal } }

    // MARK: Plan

    /// Rows the user unticked. Everything on the Bersihkan screen is safe, so it starts ticked.
    private var unticked: Set<String> = []
    private(set) var isRunningPlan = false
    /// Shown in the plan panel until dismissed.
    private(set) var planResults: [PlanResult]?

    var cleanItems: [PlanItem] {
        guard let storage else { return [] }
        return doneWork.map { PlanItem(target: .worktree($0), bytes: storage.worktrees[$0.worktree.path] ?? 0) }
            + storage.caches.map { PlanItem(target: .cache($0.kind), bytes: $0.bytes) }
    }

    var planItems: [PlanItem] { cleanItems.filter(isPlanned) }

    func isPlanned(_ item: PlanItem) -> Bool { !unticked.contains(item.id) }

    func toggle(_ item: PlanItem) {
        if unticked.remove(item.id) == nil { unticked.insert(item.id) }
    }

    func dismissResults() { planResults = nil }

    /// Deletes for good. Only the confirmation in PlanPanel calls this.
    func runPlan() async {
        guard !isRunningPlan, !isScanningWork else { return }
        isRunningPlan = true
        let items = planItems
        let openApps = OpenApps.names()
        var results: [PlanResult] = []
        for item in items {
            let outcome = await Task.detached(priority: .userInitiated) {
                switch item.target {
                case .worktree(let work): Cleaner.removeWorktree(work)
                case .cache(let kind): Cleaner.clean(kind, openApps: openApps)
                }
            }.value
            results.append(PlanResult(item: item, outcome: outcome))
        }
        planResults = results
        isRunningPlan = false
        await scanWork()
    }

    private(set) var usage: SystemUsage?

    /// Runs until the window closes; the owning view's task cancels it.
    func watchUsage() async {
        while !Task.isCancelled {
            usage = SystemScanner.usage()
            try? await Task.sleep(for: .seconds(2))
        }
    }

    func scanWork() async {
        guard !isScanningWork else { return }
        isScanningWork = true
        defer { isScanningWork = false }
        let scan = await WorkScanner.scan(roots: [FileManager.default.homeDirectoryForCurrentUser])
        work = scan
        workScannedAt = Date()
        // Sizes take longer, so the list is already on screen while they are measured.
        storage = await StorageScanner.scan(scan, openApps: OpenApps.names())
    }
}
