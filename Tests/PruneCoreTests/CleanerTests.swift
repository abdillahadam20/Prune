import Foundation
import Testing
@testable import PruneCore

/// A repo with one worktree, "../done", whose branch is merged into main.
private func mergedWorktree(_ box: Sandbox) throws -> WorkItem {
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.write("app/.gitignore", ".env*\nnode_modules\n")
    try box.commit("readme", in: "app")
    try box.git(["worktree", "add", "-q", "-b", "feat/done", "../done"], in: "app")
    try box.commit("feature", in: "done")
    try box.git(["merge", "-q", "--no-ff", "-m", "merge", "feat/done"], in: "app")
    return try #require(item(box))
}

private func item(_ box: Sandbox) -> WorkItem? {
    WorkScanner.inspect(repo: box.folder("app")).first { !$0.worktree.isMain }
}

private func exists(_ box: Sandbox, _ path: String) -> Bool {
    FileManager.default.fileExists(atPath: box.folder(path).path)
}

@Test func removesMergedWorktreeAndItsBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let done = try mergedWorktree(box)
    try box.write("done/node_modules/x/index.js", String(repeating: "x", count: 500_000))

    guard case .done(let freed, let note) = Cleaner.removeWorktree(done) else { Issue.record("not removed"); return }

    #expect(freed >= 500_000 && note == nil)
    #expect(!exists(box, "done"))
    #expect(try box.git(["branch", "--list", "feat/done"], in: "app").isEmpty)
    #expect(exists(box, "app/feature"))
}

@Test func keepsWorktreeThatChangedAfterTheScan() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let done = try mergedWorktree(box)

    try box.write("done/new.txt")
    #expect(Cleaner.removeWorktree(done) == .skipped(.changedSinceScan))
    try box.git(["add", "."], in: "done")
    try box.git(["commit", "-q", "-m", "late"], in: "done")
    #expect(Cleaner.removeWorktree(done) == .skipped(.changedSinceScan))
    #expect(exists(box, "done/new.txt"))
}

@Test func keepsIgnoredFilesThatExistNowhereElse() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let done = try mergedWorktree(box)

    try box.write("app/.env", "A=1")
    try box.write("done/.env", "A=1")
    #expect(item(box)?.category() == .done)

    try box.write("done/.env", "A=secret")
    #expect(item(box)?.localOnlyFiles == [".env"])
    #expect(item(box)?.category() == .needsCheck)
    #expect(Cleaner.removeWorktree(done) == .skipped(.changedSinceScan))
    #expect(exists(box, "done/.env"))
}

@Test func keepsLockedAndBusyWorktrees() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let done = try mergedWorktree(box)

    try box.git(["worktree", "lock", "../done"], in: "app")
    #expect(item(box)?.category() == .needsCheck)
    #expect(Cleaner.removeWorktree(done) == .skipped(.changedSinceScan))
    try box.git(["worktree", "unlock", "../done"], in: "app")

    let program = Process()
    program.executableURL = URL(fileURLWithPath: "/bin/sleep")
    program.arguments = ["20"]
    program.currentDirectoryURL = box.folder("done")
    try program.run()
    defer { program.terminate() }
    #expect(item(box)?.runningProgram == "sleep")
    #expect(item(box)?.category() == .active)
    #expect(Cleaner.removeWorktree(done) == .skipped(.changedSinceScan))
    #expect(exists(box, "done"))
}

@Test func neverRemovesTheMainFolder() throws {
    let box = try Sandbox()
    defer { box.remove() }
    _ = try mergedWorktree(box)
    let main = try #require(WorkScanner.inspect(repo: box.folder("app")).first { $0.worktree.isMain })
    #expect(Cleaner.removeWorktree(main) == .skipped(.changedSinceScan))
    #expect(exists(box, "app/readme"))
}

@Test func cleansOnlyCachesNobodyUses() throws {
    let box = try Sandbox()
    defer { box.remove() }
    for name in ["com.apple.Safari", "CloudKit", "Google", "com.tool.idle", "Homebrew"] {
        try box.write("Library/Caches/\(name)/data", String(repeating: "x", count: 50_000))
    }
    try box.write("precious/keep.txt")
    try FileManager.default.createSymbolicLink(at: box.folder("Library/Caches/link"), withDestinationURL: box.folder("precious"))

    guard case .done(let freed, nil) = Cleaner.clean(.apps, home: box.root, openApps: ["google"]) else {
        Issue.record("not cleaned"); return
    }
    #expect(freed >= 100_000)
    let left = try FileManager.default.contentsOfDirectory(atPath: box.folder("Library/Caches").path).sorted()
    #expect(left == ["CloudKit", "Google", "com.apple.Safari"])
    #expect(exists(box, "precious/keep.txt"))
}

@Test func cleansGoLikeGoItself() throws {
    let box = try Sandbox()
    defer { box.remove() }
    for file in ["0a/one-a", "ff/two-d", "fuzz/example.com/FuzzParse/seed", "README", "trim.txt"] { try box.write("Library/Caches/go-build/\(file)") }
    let found = { (kind: CacheKind, processes: [RunningProcess]) in
        kind.contents(home: box.root, openApps: [], processes: processes).map(\.lastPathComponent).sorted()
    }
    #expect(found(.go, []) == ["0a", "ff"])
    #expect(found(.go, [RunningProcess(name: "go", folder: "/tmp/project")]).isEmpty)
    // It has a line of its own, so it is not counted twice.
    #expect(found(.apps, []).isEmpty)
}

@Test func refusesACacheFolderThatIsALink() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("elsewhere/keep.txt")
    try FileManager.default.createDirectory(at: box.folder(".npm"), withIntermediateDirectories: true)
    try FileManager.default.createSymbolicLink(at: box.folder(".npm/_cacache"), withDestinationURL: box.folder("elsewhere"))
    #expect(Cleaner.clean(.npm, home: box.root, openApps: []) == .skipped(.inUseOrEmpty))
    #expect(exists(box, "elsewhere/keep.txt"))
}
