import Foundation
import Testing
@testable import PruneCore

/// "app" is cloned from "server.git"; "friend" is somebody else's clone.
private func clone(_ box: Sandbox) throws -> URL {
    try FileManager.default.createDirectory(at: box.folder("seed"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "seed")
    try box.write("seed/a.txt", "one\n")
    try box.write("seed/b.txt", "one\n")
    try box.write("seed/gone.txt", "bye\n")
    try box.git(["add", "."], in: "seed")
    try box.git(["commit", "-q", "-m", "First"], in: "seed")
    try box.git(["clone", "-q", "--bare", "seed", "server.git"], in: "")
    for name in ["app", "friend"] {
        try box.git(["clone", "-q", "server.git", name], in: "")
        for setting in [["user.name", "Test"], ["user.email", "test@example.com"], ["commit.gpgsign", "false"], ["gc.auto", "0"], ["maintenance.auto", "false"],
                        ["core.hooksPath", box.folder(name + "/.git/hooks").path]] {
            try box.git(["config"] + setting, in: name)
        }
    }
    return box.folder("app")
}

private func names(_ box: Sandbox, _ commit: String = "HEAD") throws -> [String] {
    try box.git(["show", "--format=", "--name-only", commit], in: "app").split(separator: "\n").map(String.init)
}

@Test func commitsOnlyTheTickedFiles() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.write("app/a.txt", "two\n")
    try box.write("app/b.txt", "two\n")
    try box.git(["add", "b.txt"], in: "app")
    try box.write("app/[new].txt", "new\n")
    try box.write("app/n.txt", "not this one\n")
    try box.write("app/.env", "TOKEN=x\n")
    try FileManager.default.removeItem(at: app.appendingPathComponent("gone.txt"))

    let copy = try #require(WorkingCopyScanner.read(app))
    #expect(copy.files.map(\.path).sorted() == [".env", "[new].txt", "a.txt", "b.txt", "gone.txt", "n.txt"])
    #expect(copy.files.filter(\.mayHoldSecrets).map(\.path) == [".env"])
    #expect(copy.author == "Test <test@example.com>" && copy.ahead == 0 && copy.isPublished)
    let new = try #require(copy.files.first { $0.path == "[new].txt" })
    #expect(WorkingCopyScanner.diff(of: new, in: app) == [.init(kind: .added, text: "new")])
    let changed = try #require(copy.files.first { $0.path == "b.txt" })
    #expect(WorkingCopyScanner.diff(of: changed, in: app) == [.init(kind: .removed, text: "one"), .init(kind: .added, text: "two")])

    let ticked = copy.files.filter { ["[new].txt", "a.txt", "gone.txt"].contains($0.path) }
    #expect(GitWriter.commit(ticked, summary: "Second", body: "Why\n# not a comment", in: copy) == .done)
    #expect(try names(box) == ["[new].txt", "a.txt", "gone.txt"])
    #expect(try box.git(["log", "-1", "--format=%B"], in: "app").trimmed == "Second\n\nWhy\n# not a comment")
    #expect(try box.git(["status", "--porcelain"], in: "app").split(separator: "\n") == ["M  b.txt", "?? .env", "?? n.txt"])
    // The screen still shows the old state.
    #expect(GitWriter.commit(ticked, summary: "Again", body: "", in: copy) == .changedMeanwhile)
}

@Test func aRefusingHookLeavesEverythingAsItWas() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // Far more output than a pipe holds.
    try box.write("app/.git/hooks/pre-commit", "#!/bin/sh\nhead -c 300000 /dev/zero | tr '\\0' x >&2\necho 'lint failed' >&2\nexit 1\n")
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: app.appendingPathComponent(".git/hooks/pre-commit").path)
    try box.write("app/n.txt")
    let copy = try #require(WorkingCopyScanner.read(app))
    guard case .failed(let words) = GitWriter.commit(copy.files, summary: "No", body: "", in: copy) else { Issue.record("committed"); return }
    #expect(words.hasSuffix("lint failed"))
    #expect(try box.git(["status", "--porcelain"], in: "app") == "?? n.txt\n")
}

@Test func pushesATaskToItsOwnBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    _ = try clone(box)
    // Made from origin/main, so git lets the new branch follow main.
    try box.git(["worktree", "add", "-q", "-b", "fix/total", "../task", "origin/main"], in: "app")
    try box.commit("c.txt", in: "task")
    let task = box.folder("task")
    let main = try box.git(["rev-parse", "main"], in: "server.git")

    let copy = try #require(WorkingCopyScanner.read(task))
    #expect(copy.ahead == 1 && !copy.isPublished && copy.mainBranch == "main")
    #expect(GitWriter.push(copy) == .done)
    #expect(try box.git(["rev-parse", "main"], in: "server.git") == main)
    #expect(try box.git(["rev-parse", "fix/total"], in: "server.git").trimmed == copy.head)
    let after = try #require(WorkingCopyScanner.read(task))
    #expect(after.ahead == 0 && after.isPublished)
}

@Test func neverOverwritesWhatOthersPushed() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.commit("friend.txt", in: "friend")
    try box.git(["push", "-q"], in: "friend")

    // Nothing of our own: the update just moves forward, and keeps the open change.
    try box.write("app/a.txt", "mine\n")
    #expect(GitWriter.update(try #require(WorkingCopyScanner.read(app))) == .done)
    #expect(FileManager.default.fileExists(atPath: box.folder("app/friend.txt").path))
    #expect(try String(contentsOf: box.folder("app/a.txt"), encoding: .utf8) == "mine\n")

    try box.commit("friend2.txt", in: "friend")
    try box.git(["push", "-q"], in: "friend")
    try box.commit("own.txt", in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    #expect(GitWriter.push(copy) == .serverIsAhead)
    #expect(GitWriter.update(copy) == .diverged)
    #expect(try box.git(["rev-parse", "HEAD"], in: "app").trimmed == copy.head)
}

@Test func stopsDuringAnUnfinishedMerge() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.git(["switch", "-q", "-c", "side"], in: "app")
    try box.commit("a.txt", in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.commit("a.txt", in: "app")
    _ = try? box.git(["merge", "side"], in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    #expect(copy.isUnfinished)
    #expect(GitWriter.commit(copy.files, summary: "x", body: "", in: copy) == .changedMeanwhile)
}

@Test func buildsTheRequestPage() {
    let page = { WebPage(remote: $0)?.newRequest(from: "fix/a#1", into: "main")?.absoluteString }
    #expect(page("git@github.com:a/b.git") == "https://github.com/a/b/compare/main...fix/a%231?expand=1")
    #expect(page("https://gitlab.com/g/b.git")?.hasPrefix("https://gitlab.com/g/b/-/merge_requests/new?merge_request") == true)
    #expect(GitWriter.clean("fatal: https://me:secret@host.com/a") == "fatal: https://host.com/a")
}
