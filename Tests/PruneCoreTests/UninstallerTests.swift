import Foundation
import Testing
@testable import PruneCore

private func addApp(_ box: Sandbox, _ name: String, id: String, program: String? = nil) throws {
    let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleExecutable": program ?? name], format: .xml, options: 0)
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

@Test func leavesAnOpenAppAlone() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Sleeper", id: "dev.sample.sleeper")
    let app = try #require(find(box).first)
    #expect(app.blocker == nil)
    let binary = box.folder("Applications/Sleeper.app/Contents/MacOS/Sleeper")
    try FileManager.default.removeItem(at: binary)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: binary)
    // macOS kills a copy of its own programs, unless it gets a signature of its own.
    let signing = try Process.run(URL(fileURLWithPath: "/usr/bin/codesign"), arguments: ["-f", "-s", "-", binary.path])
    signing.waitUntilExit()
    #expect(signing.terminationStatus == 0)
    let program = Process()
    program.executableURL = binary
    // Longer than a busy build machine needs to get to the end of this test.
    program.arguments = ["600"]
    try program.run()
    defer { program.terminate() }
    #expect(uninstall(app, box) == .skipped(.stillRunning))
    // Not an app that can be asked to quit, so it is left running.
    #expect(find(box).first?.isRunning == true)
    // This test started it, so the answer names a program, and comes long before the patience is over.
    let reason = await AppQuitter.quitAll(of: app.url, patienceWithOthers: .milliseconds(300))
    guard case .usedBy(let name) = reason else {
        Issue.record("Should say which program uses it, not \(String(describing: reason))")
        return
    }
    #expect(!name.isEmpty && program.isRunning)
    #expect(exists(box, "Applications/Sleeper.app"))
}

@Test func aWidgetIsNotAnOpenApp() {
    let app = URL(fileURLWithPath: "/Applications/Paint.app")
    let isRunning = { InstalledAppScanner.isRunning("/Applications/" + $0, of: app) }
    #expect(isRunning("Paint.app/Contents/MacOS/Paint") && isRunning("Paint.app/Contents/Resources/server"))
    #expect(isRunning("Paint.app/Contents/PlugIns/tool"))
    #expect(!isRunning("Paint.app/Contents/PlugIns/Widget.appex/Contents/MacOS/Widget"))
    #expect(!isRunning("Paint.app/Contents/Extensions/Share.appex/Contents/MacOS/Share") && !isRunning("Paint.app.old/x"))
}

@Test func keepsTheFilesWhenTheAppCannotMove() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try box.write("Library/Preferences/dev.sample.paint.plist")
    let app = try #require(find(box).first)
    let result = Uninstaller.uninstall(app, home: box.root, folders: [box.folder("Applications")]) { _ in throw CocoaError(.fileWriteNoPermission) }
    #expect(result == .failed(.notPermitted))
    #expect(exists(box, "Library/Preferences/dev.sample.paint.plist"))
}

@Test func recognisesHomebrewCasks() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try FileManager.default.createDirectory(at: box.folder("brew/Caskroom/paint/1.0"), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(at: box.folder("brew/Caskroom/paint/1.0/Paint.app"), withDestinationURL: box.folder("Applications/Paint.app"))
    let casks = InstalledAppScanner.homebrewCasks(prefixes: [box.folder("brew").path])
    #expect(casks == [box.folder("Applications/Paint.app").resolvingSymlinksInPath().path: HomebrewCask(name: "paint", prefix: box.folder("brew"))])
}

@Test func letsHomebrewRemoveItsOwnApp() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try box.write("Library/Preferences/dev.sample.paint.plist")
    let receipt = #"{"uninstall_flight_blocks": false, "uninstall_artifacts": [{"app": ["Paint.app"]}]}"#
    try box.write("brew/Caskroom/paint/.metadata/INSTALL_RECEIPT.json", receipt)
    let cask = HomebrewCask(name: "paint", prefix: box.folder("brew"))
    let url = box.folder("Applications/Paint.app"), folders = [box.folder("Applications")]
    let casks = [url.resolvingSymlinksInPath().path: cask]
    let app = try #require(InstalledAppScanner.find(home: box.root, folders: folders, casks: casks).first)
    #expect(app.blocker == nil && app.cask == cask)

    var trashed: [String] = []
    let run = { (app: InstalledApp, casks: [String: HomebrewCask], brew: @escaping (HomebrewCask) -> Bool) in
        Uninstaller.uninstall(app, home: box.root, folders: folders, casks: casks, trash: { trashed.append($0.lastPathComponent) }, brew: brew)
    }
    // Homebrew refuses: the app and its files stay.
    #expect(run(app, casks) { _ in false } == .failed(.homebrewRefused(command: "brew uninstall --cask paint")))
    // Homebrew took it over after the question promised the Trash.
    var before = app
    before.cask = nil
    #expect(run(before, casks) { _ in Issue.record("must not run"); return true } == .skipped(.changedSinceScan))
    #expect(trashed.isEmpty)

    guard case .done(_, nil) = run(app, casks, { _ in (try? FileManager.default.removeItem(at: url)) != nil }) else { Issue.record("not uninstalled"); return }
    #expect(trashed == ["dev.sample.paint.plist"])
}

@Test func letsFinderMoveAnAppThatTakesAPassword() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Tunnel", id: "dev.sample.tunnel")
    try box.write("Applications/Tunnel.app/Contents/Library/SystemExtensions/a")
    try box.write("Library/Preferences/dev.sample.tunnel.plist")
    let app = try #require(find(box).first)
    #expect(app.asksPassword && app.blocker == nil)
    var trashed: [String] = []
    let run = { (finder: @escaping (URL) -> Finder.Answer) in
        Uninstaller.uninstall(app, home: box.root, folders: [box.folder("Applications")], casks: [:], trash: { trashed.append($0.lastPathComponent) }, finder: finder)
    }
    #expect(run { _ in .cancelled } == .skipped(.cancelled) && run { _ in .notAllowed } == .failed(.finderNotAllowed))
    // Finder says yes and the app is still there.
    #expect(run { _ in .moved } == .failed(.notPermitted) && trashed.isEmpty)
    guard case .done(_, nil) = run({ (try? FileManager.default.removeItem(at: $0)) == nil ? .failed : .moved }) else { Issue.record("not uninstalled"); return }
    #expect(trashed == ["dev.sample.tunnel.plist"])

    #expect(Finder.answer(status: 1, errors: "execution error: Finder got an error: User canceled. (-128)") == .cancelled)
    #expect(Finder.answer(status: 1, errors: "Not authorized to send Apple events to Finder. (-1743)") == .notAllowed)
    #expect(Finder.answer(status: 1, errors: "?") == .failed && Finder.answer(status: 0, errors: "") == .moved)
}

@Test func leavesHarderCasksToTheTerminal() {
    let isSimple = { (parts: String, blocks: String) in
        HomebrewCask.isSimple(receipt: Data(#"{"uninstall_flight_blocks": \#(blocks), "uninstall_artifacts": [\#(parts)]}"#.utf8), prefix: "/opt/homebrew") { $0 == "system.one" }
    }
    let app = #"{"app": ["Paint.app"]}"#
    let with = { (steps: String) in isSimple(app + #", {"uninstall": [\#(steps)]}"#, "false") }
    #expect(isSimple(app, "false") && isSimple(app + #", {"binary": ["/Applications/Paint.app/x"]}, {"zap": [{"trash": "/Library/x"}]}"#, "false"))
    #expect(with(#"{"quit": "a.b", "launchctl": "user.one", "script": {"executable": "x"}}"#))
    #expect(!isSimple(app, "true") && !isSimple(app + "," + app, "false") && !isSimple(#"{"pkg": ["x.pkg"]}"#, "false"))
    #expect(!isSimple(app + #", {"binary": ["x", {"target": "/usr/local/bin/x"}]}"#, "false"))
    #expect(!with(#"{"launchctl": ["user.one", "system.one"]}"#) && !with(#"{"launchctl": "a.*"}"#))
    #expect(!with(#"{"script": {"executable": "x", "sudo": true}}"#) && !with(#"{"delete": "~/x"}"#) && !with(#"{"pkgutil": "a.b"}"#))
    #expect(!HomebrewCask(name: "none", prefix: URL(fileURLWithPath: "/nowhere")).isSimple)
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
    app.isRunning = true
    #expect(!app.isRare())
}

@Test func leavesTheFilesTheUserUnticked() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try box.write("Library/Preferences/dev.sample.paint.plist")
    try box.write("Library/Application Support/Paint/drawing", String(repeating: "x", count: 300_000))
    let app = try #require(await InstalledAppScanner.scan(home: box.root, folders: [box.folder("Applications")]).first)
    let drawings = try #require(app.leftovers.first { $0.lastPathComponent == "Paint" })
    #expect(app.leftoverSizes.count == 2 && app.leftoverSizes[drawings]! >= 300_000 && app.installedAt != nil)

    let chosen = app.keeping([drawings])
    #expect(chosen.leftovers.map(\.lastPathComponent) == ["dev.sample.paint.plist"])
    #expect(chosen.leftoverBytes == app.leftoverBytes - app.leftoverSizes[drawings]!)
    guard case .done(let freed, nil) = uninstall(chosen, box) else { Issue.record("not uninstalled"); return }
    #expect(freed < 300_000)
    #expect(exists(box, "Library/Application Support/Paint/drawing") && !exists(box, "Library/Preferences/dev.sample.paint.plist"))
    #expect(!exists(box, "Applications/Paint.app"))
}

@Test func sortsApps() {
    let app = { (name: String, bytes: Int64, installed: Double?) in
        InstalledApp(url: URL(fileURLWithPath: "/\(name).app"), bundleID: "a.b", name: name, lastSign: nil, evidence: nil, leftovers: [],
                     appBytes: bytes, leftoverBytes: 0, blocker: nil, installedAt: installed.map(Date.init(timeIntervalSince1970:)))
    }
    let apps = [app("beta", 5, 100), app("Alpha", 5, nil), app("gamma", 9, 50)]
    #expect(InstalledAppOrder.size.sorted(apps).map(\.name) == ["gamma", "Alpha", "beta"])
    #expect(InstalledAppOrder.name.sorted(apps).map(\.name) == ["Alpha", "beta", "gamma"])
    #expect(InstalledAppOrder.installed.sorted(apps).map(\.name) == ["beta", "gamma", "Alpha"])
}

// MARK: Files outside Library

private func addTool(_ box: Sandbox) throws {
    try addApp(box, "Paint", id: "dev.sample.paint", program: "paint-app")
    for file in [".config/paint-app/settings.json", ".local/share/paint-core/bin/core", ".local/state/paint-core/log", ".cache/Paint/a",
                 "Library/Preferences/paint-app.plist", ".config/painter/keep", ".config/other/keep"] { try box.write(file) }
    let bin = box.folder(".local/bin")
    try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
    for (name, target) in ["paint": "Applications/Paint.app/Contents/MacOS/Paint", "pc": ".local/share/paint-core/bin/core", "other": ".config/other/keep"] {
        try FileManager.default.createSymbolicLink(at: bin.appendingPathComponent(name), withDestinationURL: box.folder(target))
    }
}

private func names(_ files: [URL], in box: Sandbox) -> Set<String> {
    Set(files.map { String($0.path.dropFirst(box.root.path.count + 1)) })
}

@Test func offersFilesOutsideLibraryWithoutTakingThem() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addTool(box)
    let app = try #require(find(box).first)
    // A link into the app is dead without it, so that one is sure.
    #expect(names(app.leftovers, in: box) == [".local/bin/paint"])
    #expect(names(app.possibleLeftovers, in: box) == [".config/paint-app", ".local/share/paint-core", ".local/state/paint-core", ".cache/Paint",
                                                      "Library/Preferences/paint-app.plist", ".local/bin/pc"])
    guard case .done(_, nil) = uninstall(app, box) else { Issue.record("not uninstalled"); return }
    #expect(exists(box, ".config/paint-app/settings.json") && exists(box, ".local/share/paint-core/bin/core"))
    #expect(!InstalledAppScanner.exists(box.folder(".local/bin/paint")))
}

@Test func takesTheFilesOutsideLibraryTheUserTicked() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addTool(box)
    try box.write(".config/paint-app/big", String(repeating: "x", count: 300_000))
    let app = try #require(await InstalledAppScanner.scan(home: box.root, folders: [box.folder("Applications")]).first)
    #expect(app.leftoverBytes < 300_000)
    let chosen = app.adding(Set(app.possibleLeftovers.filter { $0.path.contains(".config") || $0.lastPathComponent == "pc" }))
    #expect(chosen.leftoverBytes >= 300_000 && chosen.possibleLeftovers.count == app.possibleLeftovers.count - 2)
    guard case .done(_, nil) = uninstall(chosen, box) else { Issue.record("not uninstalled"); return }
    #expect(!exists(box, ".config/paint-app") && !InstalledAppScanner.exists(box.folder(".local/bin/pc")))
    // Only the link went, not what it led to.
    #expect(exists(box, ".local/share/paint-core/bin/core") && exists(box, ".config/painter/keep") && exists(box, ".config/other/keep"))
}

@Test func givesFilesOutsideLibraryToTheAppThatFitsBestAndLeavesLinks() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addApp(box, "Paint", id: "dev.sample.paint")
    try addApp(box, "Paint Pro", id: "dev.sample.pro")
    for file in [".config/paint/a", ".config/paint-pro/a", "dotfiles/share/paint/a"] { try box.write(file) }
    try FileManager.default.createDirectory(at: box.folder(".local"), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(at: box.folder(".local/share"), withDestinationURL: box.folder("dotfiles/share"))
    try FileManager.default.createSymbolicLink(at: box.folder(".config/paint-linked"), withDestinationURL: box.folder("dotfiles"))
    let found = Dictionary(uniqueKeysWithValues: find(box).map { ($0.name, names($0.possibleLeftovers, in: box)) })
    #expect(found == ["Paint": [".config/paint"], "Paint Pro": [".config/paint-pro"]])
}

@Test func leavesFilesOutsideLibraryWhileAProgramRunsFromThem() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try addTool(box)
    let core = box.folder(".local/share/paint-core/bin/core")
    try FileManager.default.removeItem(at: core)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: "/bin/sleep"), to: core)
    // macOS kills a copy of its own programs, unless it gets a signature of its own.
    let signing = try Process.run(URL(fileURLWithPath: "/usr/bin/codesign"), arguments: ["-f", "-s", "-", core.path])
    signing.waitUntilExit()
    let before = try #require(find(box).first)
    #expect(!before.possibleLeftovers.isEmpty && before.possibleUsedBy == nil)
    let program = Process()
    program.executableURL = core
    program.arguments = ["600"]
    try program.run()
    defer { program.terminate() }
    #expect(find(box).first?.possibleUsedBy == "core")
    // It started after the user ticked them.
    guard case .done(_, .leftoversKept(let kept)) = uninstall(before.adding(Set(before.possibleLeftovers)), box) else { Issue.record("should say what stayed"); return }
    #expect(kept == before.possibleLeftovers.count && program.isRunning)
    #expect(exists(box, ".config/paint-app/settings.json") && !exists(box, "Applications/Paint.app"))
}
