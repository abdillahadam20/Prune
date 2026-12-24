import Foundation
import Testing
@testable import PruneCore

private let big = String(repeating: "x", count: 300_000)

@Test func knowsWhatBelongsToMacOS() {
    let isOff = { OffLimits.contains(path: $0) }
    for name in ["com.apple.Music", "COM.Apple.TV", "Music", "itunes", "TV", "Podcasts", "AddressBook", "MobileSync", "com.apple.TCC"] {
        #expect(isOff("/u/Library/Application Support/\(name)") && isOff("/u/Library/Caches/\(name)"), "\(name)")
    }
    #expect(isOff("/Volumes/Old/Family.photoslibrary") && isOff("/u/Music/Music/Music Library.musiclibrary"))
    // The user's own folders, and an app that only sounds alike.
    #expect(!isOff("/Volumes/Old/Music") && !isOff("/u/Projects/com.apple.sample") && !isOff("/u/Library/Caches/Music Maker"))
    #expect(!isOff("/u/Library/Caches/com.applestore") && !isOff("/u/Library/Caches"))
    #expect(!isOff("/u/Library/Developer/Xcode/iOS DeviceSupport/17/Symbols/System/Library/Caches/com.apple.dyld"))
}

@Test func neverListsOrMeasuresWhatBelongsToMacOS() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    for folder in ["Library/Application Support", "Library/Caches"] {
        for name in ["com.apple.Music", "com.apple.avfoundation", "Music", "iTunes", "MobileSync"] { try box.write("\(folder)/\(name)/data", big) }
        try box.write("\(folder)/Notes/data")
    }
    let map = await DiskMapScanner.scan(home: box.root)
    for path in ["Library/Application Support", "Library/Caches"] {
        let folder = try #require(map.first { $0.path == path })
        #expect(folder.parts.map(\.name) == ["Notes"] && folder.bytes < 100_000)
        #expect(await DiskMapScanner.contents(of: box.folder(path)).map(\.name) == ["Notes"])
        // Opened or measured directly, and from a folder above.
        #expect(await DiskMapScanner.contents(of: box.folder("\(path)/Music")).isEmpty)
        #expect(FolderSize.measure(box.folder("\(path)/com.apple.Music")).total == 0)
    }
    #expect(FolderSize.measure(box.root).total < 200_000)
    #expect(CacheKind.apps.contents(home: box.root, openApps: [], processes: []).map(\.lastPathComponent) == ["Notes"])
}

@Test func leavesOutMediaLibrariesAndAMovedHomeOnAnotherDisk() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Photos/Family.photoslibrary/originals/a", big)
    try box.write("Photos/Old/Deep.musiclibrary/a", big)
    try box.write("Photos/Old/b")
    try box.write("Top.photoslibrary/a", big)
    try box.write("Music/song.mp3", big)
    try box.write("Users/dina/Library/c", big)
    try box.write("Users/shared/d")

    let map = await DiskMapScanner.scan(disk: box.root, home: box.folder("Users/dina"))
    #expect(Set(map.map(\.path)) == ["Photos", "Music", "Users"])
    #expect(map.first?.path == "Music")
    let photos = try #require(map.first { $0.path == "Photos" })
    #expect(photos.parts.map(\.name) == ["Old"] && photos.bytes < 100_000)
    #expect(map.first { $0.path == "Users" }?.parts.map(\.name) == ["shared"])
}

@Test func anAppNamedLikeAppleMusicTakesNothingOfItAlong() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Library/Application Support/Music/data")
    try box.write("Library/Caches/dev.sample.music/data")
    let files = InstalledAppScanner.leftovers(bundleID: "dev.sample.music", name: "Music", home: box.root)
    #expect(files.map(\.lastPathComponent) == ["dev.sample.music"])
}

@Test func leavesTheMediaFoldersOfAChosenHomeAlone() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    for name in ["Music", "Movies", "Pictures", "Novel", "Novel/Music"] { try box.write("\(name)/a.txt") }
    let home = await FolderScanner.scan(chosen: box.root, home: box.root)
    #expect(home.folders.map(\.url.lastPathComponent) == ["Novel"])
    let inside = await FolderScanner.scan(chosen: box.folder("Novel"), home: box.root)
    #expect(inside.folders.contains { $0.url.lastPathComponent == "Music" })
}
