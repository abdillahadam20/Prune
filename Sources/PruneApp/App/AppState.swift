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
        storage = await StorageScanner.scan(scan)
    }
}
