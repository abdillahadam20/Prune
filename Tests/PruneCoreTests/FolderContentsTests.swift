import Foundation
import Testing
@testable import PruneCore

private let page = String(repeating: "x", count: 5000)

private func age(_ url: URL, days: Double) throws {
    try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-days * 86_400)], ofItemAtPath: url.path)
}

/// The files are made now, and macOS notes that date too. Looking from the future makes them old.
private func later(_ days: Double) -> Date { Date().addingTimeInterval(days * 86_400) }

private func scan(_ box: Sandbox, _ path: String, now: Date = Date()) async -> [String: FolderEntry] {
    let found = await FolderContentsScanner.scan(box.folder(path), home: box.folder("home"), now: now)
    return Dictionary(uniqueKeysWithValues: found.entries.map { ($0.name, $0) })
}

private func bin(_ box: Sandbox) throws -> Remover.Move {
    let bin = box.folder("bin")
    try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
    return { try FileManager.default.moveItem(at: $0, to: bin.appendingPathComponent($0.lastPathComponent)) }
}

private func exists(_ box: Sandbox, _ path: String) -> Bool { FileManager.default.fileExists(atPath: box.folder(path).path) }

@Test func putsEveryEntryInOneGroup() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    for name in ["app.dmg", "app copy.dmg"] { try box.write("home/Downloads/\(name)", page) }
    for name in ["letter.pdf", "letter (1).pdf", "letter (2).pdf"] { try box.write("home/Downloads/\(name)", page + "letter") }
    try box.write("home/Downloads/same size.pdf", page + "retter")
    try box.write("home/Downloads/Photos/one.jpg", page)
    try box.write("home/Downloads/Photos/.hidden", page)
    for name in ["photos.tar.gz", "other.zip"] { try box.write("home/Downloads/\(name)", name + page) }
    try box.write("home/Downloads/Screenshot 1.png", "shot" + page)
    try box.write("home/Downloads/.secret", page)
    try box.write("home/Downloads/~$letter.docx", page)
    try FileManager.default.createSymbolicLink(at: box.folder("home/Downloads/link"), withDestinationURL: box.folder("home/Downloads/Photos"))

    let fresh = await scan(box, "home/Downloads")
    #expect(fresh.count == 10)
    #expect(fresh["app.dmg"]?.group == .installer && fresh["app copy.dmg"]?.group == .installer)
    #expect(fresh["letter.pdf"]?.group == .rest && fresh["letter (1).pdf"]?.twin?.lastPathComponent == "letter.pdf")
    #expect(fresh["letter (2).pdf"]?.group == .twin && fresh["same size.pdf"]?.group == .rest)
    #expect(fresh["photos.tar.gz"]?.group == .unpacked && fresh["other.zip"]?.group == .rest)
    #expect(fresh["Screenshot 1.png"]?.group == .rest)
    #expect(fresh["Photos"]?.kind == .folder && fresh["Photos"]?.fileCount == 2)
    #expect(fresh.values.allSatisfy { $0.bytes > 0 && $0.blocker == nil })

    let old = await scan(box, "home/Downloads", now: later(40))
    #expect(old["Screenshot 1.png"]?.group == .screenshot && old["letter.pdf"]?.group == .rest)
    let older = await scan(box, "home/Downloads", now: later(200))
    #expect(older["letter.pdf"]?.group == .untouched && older["Photos"]?.group == .untouched)
    #expect(older["app.dmg"]?.group == .installer && older["letter (1).pdf"]?.group == .twin)
}

@Test func neverOffersProjectsOrWhatEveryMacHas() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("home/Documents/Code/app/.git/HEAD")
    try box.write("home/Documents/Code/app/src/main.swift")
    try box.write("home/Documents/Task/.git", "gitdir: elsewhere")
    try box.write("home/Documents/notes.txt")
    try box.write("home/Library/Caches/thing.zip")
    try box.write("home/setup.pkg")

    let documents = await scan(box, "home/Documents")
    #expect(documents["Code"]?.blocker == .project && documents["Task"]?.blocker == .project && documents["notes.txt"]?.blocker == nil)
    #expect(await scan(box, "home/Documents/Code/app/src")["main.swift"]?.blocker == .project)
    let home = await scan(box, "home")
    #expect(home["Documents"]?.blocker == .system && home["Library"]?.blocker == .system && home["setup.pkg"]?.blocker == nil)
    #expect(await scan(box, "home/Library/Caches")["thing.zip"]?.blocker == .system)
    #expect(await scan(box, ".")["home"]?.blocker == .system)
    #expect(OffLimits.isSystemPlace(URL(fileURLWithPath: "/Applications/Some.app"), home: box.root))

    for entry in [documents["Code"], home["Documents"], home["Library"]].compactMap(\.self) {
        #expect(Remover.remove(entry, .permanent, home: box.folder("home")) == .skipped(.offLimits))
    }
    // The project came after the scan.
    let notes = await scan(box, "home")
    #expect(notes.count == 3)
    #expect(exists(box, "home/Documents/Code/app/.git/HEAD"))
    #expect(await FolderContentsScanner.scan(box.folder("missing")).isReadable == false)
}

@Test func removesOnlyWhatIsStillTheSame() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    let home = box.folder("home")
    for name in ["a.pdf", "a (1).pdf", "a (2).pdf"] { try box.write("home/Downloads/\(name)", page) }
    try box.write("home/Downloads/Trip/one.jpg", page)
    try box.write("home/Downloads/Work/one.txt", page)
    try box.write("home/Downloads/edited.txt", page + "e")
    let found = await scan(box, "home/Downloads")
    let trash = try bin(box)
    func remove(_ name: String) throws -> ActionOutcome { Remover.remove(try #require(found[name]), .trash, home: home, move: trash) }

    guard case .done(let freed, nil) = try remove("a (1).pdf") else { Issue.record("not moved"); return }
    #expect(freed > 0 && exists(box, "bin/a (1).pdf") && exists(box, "home/Downloads/a.pdf"))
    #expect(try remove("a (1).pdf") == .skipped(.alreadyGone))

    // The one that was going to stay is gone, so its copy is the last one.
    try FileManager.default.removeItem(at: box.folder("home/Downloads/a.pdf"))
    #expect(try remove("a (2).pdf") == .skipped(.twinGone))

    try box.write("home/Downloads/edited.txt", page + page)
    #expect(try remove("edited.txt") == .skipped(.changedSinceScan))
    try box.write("home/Downloads/Trip/two.jpg", page)
    #expect(try remove("Trip") == .skipped(.changedSinceScan))
    // It became a project after the scan.
    try box.write("home/Downloads/Work/.git/HEAD")
    #expect(try remove("Work") == .skipped(.offLimits))
    #expect(exists(box, "home/Downloads/a (2).pdf") && exists(box, "home/Downloads/Trip/one.jpg") && exists(box, "home/Downloads/Work/one.txt"))

    let again = try #require(await scan(box, "home/Downloads")["Trip"])
    guard case .done = Remover.remove(again, .permanent, home: home) else { Issue.record("not deleted"); return }
    #expect(!exists(box, "home/Downloads/Trip"))
}
