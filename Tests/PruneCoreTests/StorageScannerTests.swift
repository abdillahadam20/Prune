import Foundation
import Testing
@testable import PruneCore

@Test func countsHardLinksOnceAndOnlyFreesFilesLinkedNowhereElse() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let text = String(repeating: "x", count: 1_000_000)
    try box.write("a/own.txt", text)
    try box.write("a/shared.txt", text)
    try FileManager.default.createDirectory(at: box.folder("b"), withIntermediateDirectories: true)
    try FileManager.default.linkItem(at: box.folder("a/shared.txt"), to: box.folder("b/shared.txt"))

    let a = FolderSize.measure(box.folder("a")), b = FolderSize.measure(box.folder("b"))

    #expect(a.total >= 2_000_000)
    #expect(a.freeable >= 1_000_000 && a.freeable < 1_100_000)
    #expect(b.freeable < 100_000)
    #expect((a + b).total < 2_200_000)
    #expect((a + b).freeable == (a + b).total)
    #expect(FolderSize.measure(box.folder("nope")).total == 0)
}

@Test func nestedFoldersAreNotCountedTwice() {
    let urls = ["/r/app", "/r/app/.claude/worktrees/x", "/r/app-two"].map { URL(fileURLWithPath: $0) }
    #expect(StorageScanner.outermost(urls).map(\.path) == ["/r/app", "/r/app-two"])
}

@Test func formatsSizes() {
    let before = Language.current
    defer { Language.current = before }
    Language.current = .indonesian
    #expect(ByteFormat.gigabytes(4_520_000_000) == "4,5 GB")
    #expect(counted(2, "task", "pekerjaan") == "2 pekerjaan")
    Language.current = .english
    #expect(ByteFormat.gigabytes(4_520_000_000) == "4.5 GB")
    #expect(counted(1, "task", "pekerjaan") == "1 task")
    #expect(ByteFormat.gigabytes(38_000_000) == "38 MB")
    #expect(ByteFormat.memory(17_179_869_184, digits: 0) == "16 GB")
}

@Test func scoresRoomLeft() {
    let gb: Int64 = 1_000_000_000
    func score(free: Int64, swap: Int64, memory: Int64) -> HealthScore {
        HealthScore(SystemUsage(memoryUsed: memory * gb, memoryTotal: 16 * gb, swapUsed: swap * gb,
                                swapTotal: 20 * gb, diskFree: free * gb, diskTotal: 228 * gb))
    }
    #expect(score(free: 100, swap: 0, memory: 10).value == 100)
    #expect(score(free: 100, swap: 0, memory: 10).problems.isEmpty)
    let tight = score(free: 14, swap: 17, memory: 9)
    #expect(tight.value == 62 && tight.level == .untidy && tight.problems == [.disk, .swap])
    let full = score(free: 0, swap: 20, memory: 16)
    #expect(full.value == 5 && full.level == .troubled)
}

@Test func aCleanedCacheLeavesTheListAtOnce() {
    var scan = StorageScan(worktrees: [:], caches: [CacheItem(kind: .npm, bytes: 100), CacheItem(kind: .pnpm, bytes: 50)], projects: 0, applications: 0)
    // Freed less than was listed, but nothing was left behind.
    scan.cleaned(.npm, freed: 90, isComplete: true)
    #expect(scan.caches.map(\.kind) == [.pnpm])
    #expect(scan.cacheTotal == 50)
}

@Test func aPartlyCleanedCacheKeepsWhatIsLeft() {
    var scan = StorageScan(worktrees: [:], caches: [CacheItem(kind: .apps, bytes: 100)], projects: 0, applications: 0)
    scan.cleaned(.apps, freed: 70, isComplete: false)
    #expect(scan.cacheTotal == 30)
}
