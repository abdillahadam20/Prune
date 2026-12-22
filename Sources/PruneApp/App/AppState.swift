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
    /// Apps to quit or uninstall start unticked: only the user knows which ones still matter.
    private var tickedApps: Set<String> = []
    private(set) var isRunningPlan = false
    /// Shown in the plan panel until dismissed.
    private(set) var planResults: [PlanResult]?

    var cleanItems: [PlanItem] {
        guard let storage else { return [] }
        return doneWork.map { PlanItem(target: .worktree($0), bytes: storage.worktrees[$0.worktree.path] ?? 0) }
            + storage.caches.map { PlanItem(target: .cache($0.kind), bytes: $0.bytes) }
    }

    var appItems: [PlanItem] {
        (apps ?? []).filter { $0.program == nil }.map { PlanItem(target: .app($0), bytes: $0.memory) }
    }

    /// Apps in the Applications folders, biggest first; nil until the first scan completes.
    private(set) var installed: [InstalledApp]?

    var rareApps: [InstalledApp] { (installed ?? []).filter { $0.isRare() } }

    var uninstallItems: [PlanItem] {
        (installed ?? []).filter { $0.blocker == nil }.map { PlanItem(target: .uninstall($0), bytes: $0.bytes) }
    }

    var planItems: [PlanItem] { (cleanItems + appItems + uninstallItems).filter(isPlanned) }

    func isPlanned(_ item: PlanItem) -> Bool {
        if case .app(let app) = item.target { return app.program == nil && tickedApps.contains(item.id) }
        return item.startsTicked ? !unticked.contains(item.id) : tickedApps.contains(item.id)
    }

    func toggle(_ item: PlanItem) {
        if !item.startsTicked {
            if tickedApps.remove(item.id) == nil { tickedApps.insert(item.id) }
        } else if unticked.remove(item.id) == nil { unticked.insert(item.id) }
    }

    func dismissResults() { planResults = nil }

    /// Quits apps and deletes for good. Only the confirmation in PlanPanel calls this.
    func runPlan() async {
        guard !isRunningPlan, !isScanningWork else { return }
        isRunningPlan = true
        let items = planItems
        let openApps = OpenApps.names()
        // Together, because one app may sit waiting for an answer from the user.
        var outcomes: [String: ActionOutcome] = [:]
        await withTaskGroup(of: (String, ActionOutcome).self) { group in
            for item in items {
                guard case .app(let app) = item.target else { continue }
                group.addTask { (item.id, await AppQuitter.quit(app)) }
            }
            for await (id, outcome) in group { outcomes[id] = outcome }
        }
        // Before the caches, so an app's cache goes to the Trash with it.
        for item in items.filter(\.isUninstall) + items.filter(\.startsTicked) {
            outcomes[item.id] = await Task.detached(priority: .userInitiated) {
                switch item.target {
                case .worktree(let work): Cleaner.removeWorktree(work)
                case .cache(let kind): Cleaner.clean(kind, openApps: openApps)
                case .uninstall(let app): Uninstaller.uninstall(app)
                case .app: .skipped("bukan file")
                }
            }.value
        }
        planResults = items.compactMap { item in outcomes[item.id].map { PlanResult(item: item, outcome: $0) } }
        tickedApps = []
        isRunningPlan = false
        await refreshApps()
        await scanWork()
    }

    // MARK: Memory

    private(set) var usage: SystemUsage?
    private(set) var memoryHistory: [MemorySample] = []

    /// Apps with a Dock icon, biggest first; nil until the first reading.
    private(set) var apps: [OpenApp]?
    private let activity = AppActivity()

    var idleApps: [OpenApp] { (apps ?? []).filter(isIdle) }

    func isIdle(_ app: OpenApp) -> Bool {
        app.program == nil && activity.idleTime(of: app.pid, launchedAt: app.launchedAt) >= AppActivity.idleAfter
    }

    func useDescription(of app: OpenApp) -> String {
        if let program = app.program { return "menjalankan " + ProgramName.friendly(program) }
        if activity.isInFront(app.pid) { return "sedang dipakai" }
        let minutes = Int(activity.idleTime(of: app.pid, launchedAt: app.launchedAt) / 60)
        let length = minutes >= 60 ? "\(minutes / 60) jam" : "\(minutes) menit"
        if activity.lastUse(of: app.pid) != nil { return minutes < 1 ? "baru saja dipakai" : "tidak dipakai \(length)" }
        return minutes < 1 ? "baru mulai dicatat" : "belum dipakai \(length) ini"
    }

    private func refreshApps() async {
        apps = await Task.detached(priority: .utility) { AppScanner.openApps() }.value
    }

    func watchApps() async {
        while !Task.isCancelled {
            await refreshApps()
            try? await Task.sleep(for: .seconds(6))
        }
    }

    /// Runs until the window closes; the owning view's task cancels it.
    func watchUsage() async {
        while !Task.isCancelled {
            usage = SystemScanner.usage()
            if let usage {
                let now = Date()
                memoryHistory.append(MemorySample(date: now, used: usage.memoryUsed))
                memoryHistory.removeAll { now.timeIntervalSince($0.date) > MemoryChart.window }
            }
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
        installed = await InstalledAppScanner.scan()
    }
}
