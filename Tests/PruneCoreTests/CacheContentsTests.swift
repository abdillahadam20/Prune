import Foundation
import Testing
@testable import PruneCore

@Test func listsWhatACacheWouldLose() async throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent("prune-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: home) }
    for (name, size) in [("com.small", 20_000), ("com.big", 200_000), ("open.app", 90_000)] {
        let folder = home.appendingPathComponent("Library/Caches/\(name)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(count: size).write(to: folder.appendingPathComponent("data"))
    }
    let found = await CacheContentsScanner.scan(.apps, home: home, openApps: ["open.app"])
    #expect(found.map(\.name) == ["com.big", "com.small"] && found.allSatisfy { $0.bytes > 0 })
    #expect(await CacheContentsScanner.scan(.npm, home: home, openApps: []).isEmpty)
}
