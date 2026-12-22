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
