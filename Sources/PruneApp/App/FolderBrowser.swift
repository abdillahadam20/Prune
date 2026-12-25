import Foundation
import Observation
import PruneCore

/// Looking through folders on the Work screen: which one is open, what it holds, and what the user ticked in it.
@MainActor @Observable
final class FolderBrowser {
    enum Order: String, CaseIterable { case groups, biggest, oldest, name }
    enum Look: String { case grid, list }

    /// What was found in each folder that was read so far.
    private(set) var found: [URL: FolderContents] = [:]
    private(set) var reading: Set<URL> = []
    /// The folder whose page is open, after the ones it was opened from.
    private(set) var path: [URL] = []

    var kind: FolderEntry.Kind? { didSet { if kind != oldValue { group = nil } } }
    /// Set while one group is open.
    var group: FolderEntry.Group?
    var order = Order.groups { didSet { if order != oldValue { group = nil } } }
    var query = ""
    /// Shown large next to the list.
    var shown: FolderEntry?
    var look = Look(rawValue: UserDefaults.standard.string(forKey: "folderLook") ?? "") ?? .grid {
        didSet { UserDefaults.standard.set(look.rawValue, forKey: "folderLook") }
    }

    /// By path. Nothing gets in here on its own.
    private(set) var ticked: [String: FolderEntry] = [:]

    // MARK: Moving around

    func open(_ folder: URL) {
        if let known = path.firstIndex(of: folder) { path.removeSubrange((known + 1)...) } else { path.append(folder) }
        startOver()
        Task { await read(folder) }
    }

    func back() {
        if group != nil { group = nil; return }
        if !path.isEmpty { path.removeLast() }
        startOver()
    }

    func close() {
        path = []
        startOver()
    }

    private func startOver() {
        kind = nil
        group = nil
        query = ""
        shown = nil
    }

    // MARK: Reading

    func read(_ folder: URL) async {
        guard !reading.contains(folder) else { return }
        reading.insert(folder)
        let contents = await FolderContentsScanner.scan(folder)
        reading.remove(folder)
        take(contents)
    }

    func readMissing(_ folders: [URL]) async {
        await withTaskGroup(of: Void.self) { group in
            for folder in folders where found[folder] == nil { group.addTask { await self.read(folder) } }
        }
    }

    /// Everything that was read before, because files came or went.
    func readAgain() async {
        await withTaskGroup(of: Void.self) { group in
            for folder in found.keys { group.addTask { await self.read(folder) } }
        }
    }

    func take(_ contents: FolderContents) {
        found[contents.url] = contents
        // A tick is for the file as it was when the user looked at it.
        let now = Dictionary(uniqueKeysWithValues: contents.entries.map { ($0.id, $0) })
        for (id, entry) in ticked where entry.url.deletingLastPathComponent().path == contents.url.path {
            guard let same = now[id], same.bytes == entry.bytes, same.changedAt == entry.changedAt, same.blocker == nil else { ticked[id] = nil; continue }
            ticked[id] = same
        }
        if let shown, shown.url.deletingLastPathComponent().path == contents.url.path { self.shown = now[shown.id] }
    }

    // MARK: Ticks

    func isTicked(_ entry: FolderEntry) -> Bool { ticked[entry.id] != nil }

    func toggle(_ entry: FolderEntry) { set([entry], ticked[entry.id] == nil) }

    func set(_ entries: [FolderEntry], _ isTicked: Bool) {
        for entry in entries where entry.blocker == nil { ticked[entry.id] = isTicked ? entry : nil }
    }

    /// Gone from the disk, so also from the lists until they are read again.
    func remove(_ entry: FolderEntry) {
        ticked[entry.id] = nil
        if shown?.id == entry.id { shown = nil }
        for folder in found.keys { found[folder]?.entries.removeAll { $0.id == entry.id } }
    }
}

extension [FolderEntry] {
    var total: Int64 { reduce(0) { $0 + $1.bytes } }
}
