import CoreGraphics
import Foundation
import Testing
@testable import PruneCore

@Test func mapsHiddenFoldersWithoutCountingCachesTwice() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    let big = String(repeating: "x", count: 200_000)
    try box.write(".gradle/caches/jars/a", big)
    try box.write(".gradle/wrapper/b")
    try box.write(".config/app/settings")
    try box.write("Library/Caches/player/c")
    try box.write("Library/Application Support/Notes/d")
    try box.write("Library/Application Support/AddressBook/private")
    try box.write("Library/Containers/other/e")
    try box.write("Documents/f")
    try FileManager.default.createSymbolicLink(at: box.folder(".link"), withDestinationURL: box.folder("Documents"))

    let map = await DiskMapScanner.scan(home: box.root)
    let kinds = Dictionary(uniqueKeysWithValues: map.map { ($0.path, $0.kind) })

    #expect(kinds == [".gradle/caches": .cache(.gradle), ".gradle": .tool, ".config": .data,
                      "Library/Caches": .cache(.apps), "Library/Application Support": .data])
    #expect(map.first?.path == ".gradle/caches")
    #expect(map.first { $0.path == ".gradle" }?.parts.map(\.name) == ["wrapper"])
    #expect(map.first { $0.path == "Library/Application Support" }?.parts.map(\.name) == ["Notes"])
}

@Test func listsContentsOfAnyFolder() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("cache/big/deep/a", String(repeating: "x", count: 200_000))
    try box.write("cache/small.txt")
    try FileManager.default.createSymbolicLink(at: box.folder("cache/link"), withDestinationURL: box.folder("cache/big"))

    let parts = await DiskMapScanner.contents(of: box.folder("cache"))

    #expect(parts.first?.name == "big" && parts.first?.isFolder == true)
    #expect(parts.filter(\.isFolder).count == 1)
    #expect(await DiskMapScanner.contents(of: box.folder("missing")).isEmpty)
}

@Test func tilesFillTheAreaInProportion() {
    let area = CGRect(x: 0, y: 0, width: 400, height: 300)
    let weights = [50.0, 25, 15, 10]
    let tiles = Treemap.tiles(weights, in: area)
    #expect(tiles.count == 4)
    for (tile, weight) in zip(tiles, weights) {
        #expect(abs(tile.width * tile.height - 120_000 * weight / 100) < 1)
        #expect(area.insetBy(dx: -0.01, dy: -0.01).contains(tile))
    }
    for (i, a) in tiles.enumerated() {
        for b in tiles[(i + 1)...] { #expect(a.insetBy(dx: 0.01, dy: 0.01).intersects(b) == false) }
    }
    #expect(Treemap.tiles([], in: area).isEmpty)
}

@Test func mapsAnotherDiskFromItsTop() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Photos/2024/a", String(repeating: "x", count: 200_000))
    try box.write("Backup/b")
    try box.write("notes.txt")
    try box.write(".hidden/c")
    try box.write(".Trashes/501/gone")
    let map = await DiskMapScanner.scan(disk: box.root)
    #expect(map.first?.path == "Photos" && map.first?.parts.map(\.name) == ["2024"])
    // Loose files share one entry, and nothing on another disk may be cleaned.
    #expect(Set(map.map(\.path)) == ["Photos", "Backup", ".hidden", ""])
    #expect(map.first { $0.path.isEmpty }?.parts == [.init(name: "notes.txt", bytes: map.first { $0.path.isEmpty }!.bytes, isFolder: false)])
    #expect(map.allSatisfy { $0.kind == .data })
}

@Test func showsOnlyDisksThatStay() {
    let isShown = { (change: (inout VolumeScanner.Facts) -> Void) in
        var facts = VolumeScanner.Facts(connection: "USB", total: 1_000)
        change(&facts)
        return facts.isShown
    }
    // An external disk, and a card in a built-in reader.
    #expect(isShown { _ in } && isShown { $0.isInternal = true; $0.isRemovable = true })
    #expect(!isShown { $0.isRemovable = true } && !isShown { $0.isLocal = false } && !isShown { $0.isBrowsable = false })
    #expect(!isShown { $0.connection = "Virtual Interface" } && !isShown { $0.connection = nil } && !isShown { $0.total = 0 })
    #expect(isShown { $0.isStartup = true; $0.connection = "Virtual Interface" })
}

@Test func findsTheStartupDisk() throws {
    let startup = try #require(VolumeScanner.scan().first)
    #expect(startup.isStartup && startup.url.path == "/" && startup.free > 0 && startup.free < startup.total)
    #expect(Volume(url: startup.url, name: "x", isStartup: false, free: 9, total: 100).isAlmostFull)
}
