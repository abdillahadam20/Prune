import Foundation
import Testing
@testable import PruneCore

private func addApp(_ box: Sandbox, _ name: String, id: String) throws {
    let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id], format: .xml, options: 0)
    try box.write("Applications/\(name).app/Contents/Info.plist", String(decoding: info, as: UTF8.self))
    try box.write("Applications/\(name).app/Contents/MacOS/\(name)", String(repeating: "x", count: 50_000))
}

private func find(_ box: Sandbox) -> [InstalledApp] {
    InstalledAppScanner.find(home: box.root, folders: [box.folder("Applications")])
}

private func exists(_ box: Sandbox, _ path: String) -> Bool {
    FileManager.default.fileExists(atPath: box.folder(path).path)
}

/// Stands in for the real Trash, so tests never touch the user's.
private func uninstall(_ app: InstalledApp, _ box: Sandbox) -> ActionOutcome {
    let bin = box.folder("Trash")
    return Uninstaller.uninstall(app, home: box.root, folders: [box.folder("Applications")]) { url in
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: url, to: bin.appendingPathComponent(UUID().uuidString + url.lastPathComponent))
    }
}

@Test func movesAnAppAndOnlyItsOwnFilesToTheTrash() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try addApp(box, "Paint Pro", id: "dev.sample.paint.pro")
    for file in ["Preferences/dev.sample.paint.plist", "Caches/dev.sample.paint/a", "Application Support/Paint/b",
                 "Preferences/dev.sample.paint.pro.plist", "Application Support/Paint Pro/c", "Application Support/Other/d"] {
        try box.write("Library/" + file)
    }
    let app = try #require(find(box).first { $0.name == "Paint" })
    #expect(app.leftovers.count == 3)

    guard case .done(let freed, nil) = uninstall(app, box) else { Issue.record("not uninstalled"); return }
    #expect(freed >= 50_000)
    #expect(!exists(box, "Applications/Paint.app") && !exists(box, "Library/Application Support/Paint"))
    #expect(!exists(box, "Library/Preferences/dev.sample.paint.plist"))
    #expect(exists(box, "Applications/Paint Pro.app") && exists(box, "Library/Application Support/Paint Pro/c"))
    #expect(exists(box, "Library/Preferences/dev.sample.paint.pro.plist") && exists(box, "Library/Application Support/Other/d"))
}

@Test func neverMatchesFilesOutsideTheApp() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Library/Application Support/MobileSync/backup")
    try box.write("precious/keep.txt")
    try FileManager.default.createSymbolicLink(at: box.folder("Library/Application Support/Linked"), withDestinationURL: box.folder("precious"))
    #expect(!InstalledAppScanner.isSafeID("..") && !InstalledAppScanner.isSafeID("../../Documents") && !InstalledAppScanner.isSafeID("a..b"))
    #expect(InstalledAppScanner.leftovers(bundleID: "..", name: "x", home: box.root).isEmpty)
    #expect(InstalledAppScanner.leftovers(bundleID: "dev.sample.a", name: "MobileSync", home: box.root).isEmpty)
    #expect(InstalledAppScanner.leftovers(bundleID: "dev.sample.a", name: "Linked", home: box.root).isEmpty)
    #expect(InstalledAppScanner.leftovers(bundleID: "dev.sample.a", name: "..", home: box.root).isEmpty)
}

@Test func hidesAppleAppsAndSharesNothingBetweenCopies() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Safari", id: "com.apple.Safari")
    try addApp(box, "Paint", id: "dev.sample.paint")
    try addApp(box, "Paint copy", id: "dev.sample.paint")
    try box.write("Library/Preferences/dev.sample.paint.plist")
    let apps = find(box)
    #expect(apps.map(\.name).sorted() == ["Paint", "Paint copy"])
    #expect(apps.allSatisfy { $0.leftovers.isEmpty })
}

@Test func leavesAnOpenAppAlone() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Sleeper", id: "dev.sample.sleeper")
    let app = try #require(find(box).first)
    #expect(app.blocker == nil)
    let binary = box.folder("Applications/Sleeper.app/Contents/MacOS/Sleeper")
    try FileManager.default.removeItem(at: binary)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: binary)
    let program = Process()
    program.executableURL = binary
    program.arguments = ["20"]
    try program.run()
    defer { program.terminate() }
    #expect(uninstall(app, box) == .skipped("masih berjalan"))
    #expect(exists(box, "Applications/Sleeper.app"))
}

@Test func keepsTheFilesWhenTheAppCannotMove() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try box.write("Library/Preferences/dev.sample.paint.plist")
    let app = try #require(find(box).first)
    let result = Uninstaller.uninstall(app, home: box.root, folders: [box.folder("Applications")]) { _ in throw CocoaError(.fileWriteNoPermission) }
    #expect(result == .failed("macOS tidak mengizinkan, app tidak diubah"))
    #expect(exists(box, "Library/Preferences/dev.sample.paint.plist"))
}

@Test func recognisesHomebrewCasks() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try FileManager.default.createDirectory(at: box.folder("brew/Caskroom/paint/1.0"), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(at: box.folder("brew/Caskroom/paint/1.0/Paint.app"), withDestinationURL: box.folder("Applications/Paint.app"))
    let casks = InstalledAppScanner.homebrewCasks(prefixes: [box.folder("brew").path])
    #expect(casks == [box.folder("Applications/Paint.app").resolvingSymlinksInPath().path: "paint"])
}

@Test func callsAnAppRareOnlyWithProof() {
    let day: TimeInterval = 24 * 3600
    var app = InstalledApp(url: URL(fileURLWithPath: "/x.app"), bundleID: "a.b", name: "x", lastSign: nil, evidence: nil,
                           leftovers: [], appBytes: 0, leftoverBytes: 0, blocker: nil)
    #expect(!app.isRare())
    app.lastSign = Date(timeIntervalSinceNow: -80 * day)
    #expect(!app.isRare())
    app.lastSign = Date(timeIntervalSinceNow: -100 * day)
    #expect(app.isRare())
    app.blocker = .running
    #expect(!app.isRare())
}
