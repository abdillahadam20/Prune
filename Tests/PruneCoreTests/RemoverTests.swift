import Foundation
import Testing
@testable import PruneCore

/// A repo with one worktree, "../task", that has a commit of its own and an uncommitted file.
private func openTask(_ box: Sandbox) throws -> WorkItem {
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.commit("readme", in: "app")
    try box.git(["worktree", "add", "-q", "-b", "feat/task", "../task"], in: "app")
    try box.commit("feature", in: "task")
    try box.write("task/draft.txt", "not committed")
    return try #require(item(box))
}

private func item(_ box: Sandbox) -> WorkItem? {
    WorkScanner.inspect(repo: box.folder("app")).first { !$0.worktree.isMain }
}

private func exists(_ box: Sandbox, _ path: String) -> Bool {
    FileManager.default.fileExists(atPath: box.folder(path).path)
}

/// Stands in for the Trash, so tests never touch the real one.
private func trash(_ box: Sandbox) throws -> Remover.Move {
    let bin = box.folder("bin")
    try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
    return { try FileManager.default.moveItem(at: $0, to: bin.appendingPathComponent($0.lastPathComponent)) }
}

private func folder(_ box: Sandbox, _ name: String) async throws -> FolderWork {
    try #require(await FolderScanner.scan(home: box.root, repos: []).first { $0.url.lastPathComponent == name })
}

@Test func deletesAnOpenTaskButKeepsItsBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let task = try openTask(box)
    #expect(task.category() == .active && task.canBeRemoved)

    guard case .done(_, .branchKept) = Remover.remove(task, .permanent) else { Issue.record("not removed"); return }

    #expect(!exists(box, "task") && item(box) == nil)
    #expect(try box.git(["log", "--format=%s", "-1", "feat/task"], in: "app").contains("feature"))
    #expect(Remover.remove(task, .permanent) == .skipped(.alreadyGone))
}

@Test func anOpenTaskPutBackFromTheTrashWorksAgain() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let task = try openTask(box)

    guard case .done(_, .branchKept) = Remover.remove(task, .trash, move: try trash(box)) else { Issue.record("not moved"); return }
    #expect(!exists(box, "task") && exists(box, "bin/task/draft.txt"))
    #expect(item(box)?.state == .missing)

    try FileManager.default.moveItem(at: box.folder("bin/task"), to: box.folder("task"))
    #expect(item(box) == task)
}

@Test func keepsATaskThatChangedOrIsLocked() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let task = try openTask(box)

    try box.write("task/more.txt")
    #expect(Remover.remove(task, .permanent) == .skipped(.changedSinceScan))
    try FileManager.default.removeItem(at: box.folder("task/more.txt"))
    try box.git(["worktree", "lock", "../task"], in: "app")
    #expect(Remover.remove(task, .permanent) == .skipped(.offLimits))
    #expect(exists(box, "task/draft.txt"))
}

@Test func keepsAFolderAProgramWorksIn() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    let task = try openTask(box)
    try box.write("Documents/Thesis/one.txt")
    let thesis = try await folder(box, "Thesis")
    for place in ["task", "Documents/Thesis"] {
        let program = Process()
        program.executableURL = URL(fileURLWithPath: "/bin/sleep")
        program.arguments = ["30"]
        program.currentDirectoryURL = box.folder(place)
        try program.run()
        let outcome = place == "task" ? Remover.remove(task, .permanent) : Remover.remove(thesis, .permanent)
        program.terminate()
        program.waitUntilExit()
        #expect(outcome == .skipped(.programRunning))
        #expect(exists(box, place))
    }
}

@Test func removesAFolderOnlyAsItWasSeen() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Documents/Thesis/one.txt")
    let seen = try await folder(box, "Thesis")

    try box.write("Documents/Thesis/two.txt", String(repeating: "x", count: 50_000))
    #expect(Remover.remove(seen, .permanent) == .skipped(.changedSinceScan))
    #expect(exists(box, "Documents/Thesis/two.txt"))

    let now = try await folder(box, "Thesis")
    guard case .done(_, nil) = Remover.remove(now, .trash, move: try trash(box)) else { Issue.record("not moved"); return }
    #expect(exists(box, "bin/Thesis/two.txt") && exists(box, "Documents"))
}

@Test func looseFilesGoButFoldersNextToThemStay() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Desktop/a.txt")
    try box.write("Desktop/b.txt")
    try box.write("Desktop/.hidden")
    try box.write("Desktop/Photos/c.txt")
    let loose = try await folder(box, "Desktop")
    #expect(loose.isLoose)

    guard case .done(_, nil) = Remover.remove(loose, .permanent) else { Issue.record("not removed"); return }
    #expect(!exists(box, "Desktop/a.txt") && !exists(box, "Desktop/b.txt"))
    #expect(exists(box, "Desktop/.hidden") && exists(box, "Desktop/Photos/c.txt"))
}

@Test func keepsAFolderWithAGitProjectInside() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Documents/Mix/note.txt")
    let mix = try await folder(box, "Mix")
    try box.git(["init", "-q", box.folder("Documents/Mix/code").path], in: "Documents")
    let now = try #require(FolderScanner.again(mix))
    #expect(Remover.remove(now, .permanent) == .skipped(.offLimits))
    #expect(exists(box, "Documents/Mix/note.txt"))
}

@Test func saysSoWhenNothingCouldBeMoved() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Documents/Thesis/one.txt")
    let seen = try await folder(box, "Thesis")
    #expect(Remover.remove(seen, .trash, move: { _ in throw CocoaError(.fileWriteNoPermission) }) == .failed(.notPermitted))
}
