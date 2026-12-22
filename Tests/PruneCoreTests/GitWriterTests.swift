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

/// A commit whose date is known, so the order of the branch list can be checked to the second.
private func commit(_ box: Sandbox, _ file: String, in path: String, at date: String) throws {
    try box.write("\(path)/\(file)", UUID().uuidString)
    try box.git(["add", "."], in: path)
    let settings = ["-c", "user.name=Test", "-c", "user.email=test@example.com", "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null"]
    let when = ["GIT_COMMITTER_DATE": "\(date) +0000", "GIT_AUTHOR_DATE": "\(date) +0000"]
    _ = try Shell.run("/usr/bin/git", settings + ["commit", "-q", "-m", file], in: box.folder(path), environment: when)
}

@Test func listsEveryBranchNewestFirst() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // Only on the server: friend pushed it.
    try box.git(["switch", "-q", "-c", "share"], in: "friend")
    try box.commit("share.txt", in: "friend")
    try box.git(["push", "-q", "origin", "share"], in: "friend")
    // Has a slash, and a commit of its own.
    try box.git(["switch", "-q", "-c", "fix/total"], in: "app")
    try box.commit("total.txt", in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    // Open in a second worktree, which git will not hand out twice.
    try box.git(["worktree", "add", "-q", "-b", "parked", "../parked"], in: "app")
    // Old work, so it belongs at the end.
    try box.git(["switch", "-q", "-c", "old"], in: "app")
    try commit(box, "old.txt", in: "app", at: "2020-01-01T00:00:00")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.git(["fetch", "-q"], in: "app")

    let list = try #require(BranchScanner.branches(in: app))
    #expect(list.map(\.name).sorted() == ["fix/total", "main", "old", "parked", "share"])
    #expect(list.last?.name == "old")
    #expect(list.filter { $0.name == "main" }.count == 1)
    #expect(list.first { $0.name == "main" }?.remote == nil)
    // origin/HEAD is another name for origin/main, not a branch of its own.
    #expect(!list.contains { $0.name == "HEAD" })
    #expect(list.first { $0.name == "share" }?.remote == "origin")
    #expect(list.first { $0.name == "share" }?.folder == nil)
    let parked = try #require(list.first { $0.name == "parked" })
    // git speaks the real path, which on a Mac may start with /private, so compare the end of it.
    #expect(parked.folder.map { URL(fileURLWithPath: $0).lastPathComponent } == "parked")
    #expect(parked.folder != app.path)
}

@Test func makesABranchNameOutOfWhatTheUserTyped() {
    #expect(BranchScanner.name(from: "Fix the total") == "fix-the-total")
    #expect(BranchScanner.name(from: "  Feat/New  Page! ") == "feat/new-page")
    #expect(BranchScanner.name(from: "--") == "")
    #expect(BranchScanner.name(from: "a..b") == "a.b")
}

@Test func switchingKeepsUnrelatedWork() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.git(["switch", "-q", "-c", "side"], in: "app")
    try box.commit("a.txt", in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    // Git carries it along: nothing here is in the way of the other branch.
    try box.write("app/b.txt", "mine\n")
    let copy = try #require(WorkingCopyScanner.read(app))
    let side = try #require(BranchScanner.branches(in: app)?.first { $0.name == "side" })

    #expect(GitWriter.switchTo(side, in: copy) == .done)
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "side")
    #expect(try String(contentsOf: box.folder("app/b.txt"), encoding: .utf8) == "mine\n")
}

@Test func refusesToOverwriteOpenWorkWhenSwitching() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.git(["switch", "-q", "-c", "side"], in: "app")
    try box.write("app/a.txt", "side\n")
    try box.git(["commit", "-q", "-am", "side"], in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.write("app/a.txt", "mine\n")
    let copy = try #require(WorkingCopyScanner.read(app))
    let side = try #require(BranchScanner.branches(in: app)?.first { $0.name == "side" })

    guard case .failed(let words) = GitWriter.switchTo(side, in: copy) else { Issue.record("switched"); return }
    #expect(words.contains("a.txt"))
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "main")
    #expect(try String(contentsOf: box.folder("app/a.txt"), encoding: .utf8) == "mine\n")
}

@Test func willNotSwitchToABranchAnotherWorktreeHas() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.git(["worktree", "add", "-q", "-b", "parked", "../parked"], in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    let parked = try #require(BranchScanner.branches(in: app)?.first { $0.name == "parked" })

    guard case .failed(let words) = GitWriter.switchTo(parked, in: copy) else { Issue.record("switched"); return }
    #expect(words.contains("parked"))
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "main")
}

@Test func switchingToABranchOnlyOnTheServerKeepsFollowingIt() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.git(["switch", "-q", "-c", "share"], in: "friend")
    try box.commit("share.txt", in: "friend")
    try box.git(["push", "-q", "origin", "share"], in: "friend")
    try box.git(["fetch", "-q"], in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    let share = try #require(BranchScanner.branches(in: app)?.first { $0.name == "share" })

    #expect(share.remote == "origin")
    #expect(GitWriter.switchTo(share, in: copy) == .done)
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "share")
    #expect(FileManager.default.fileExists(atPath: box.folder("app/share.txt").path))
    #expect(try box.git(["rev-parse", "--abbrev-ref", "share@{upstream}"], in: "app").trimmed == "origin/share")
}

@Test func createsABranchFromWhereItIs() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.write("app/b.txt", "mine\n")
    let copy = try #require(WorkingCopyScanner.read(app))

    #expect(GitWriter.create("fix/new", in: copy) == .done)
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "fix/new")
    #expect(try box.git(["rev-parse", "HEAD"], in: "app").trimmed == copy.head)
    #expect(try String(contentsOf: box.folder("app/b.txt"), encoding: .utf8) == "mine\n")
    // A new branch has nothing to push to yet, so git must not point it at the one it came from.
    let follows = (try? box.git(["config", "--get", "branch.fix/new.merge"], in: "app")) ?? ""
    #expect(follows.trimmed.isEmpty)

    // Taken names and names git refuses leave the user where they are.
    let now = try #require(WorkingCopyScanner.read(app))
    for name in ["fix/new", "main", "a..b", "-x", "", "with space", "bad~name"] {
        guard case .failed = GitWriter.create(name, in: now) else { Issue.record("created \(name)"); return }
        #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "fix/new")
    }
}

@Test func createsTheFirstBranchOfANewProject() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("fresh"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "fresh")
    let copy = try #require(WorkingCopyScanner.read(box.folder("fresh")))
    #expect(copy.head.isEmpty)

    // Nothing is committed yet; git still knows how to start the first branch.
    #expect(GitWriter.create("start", in: copy) == .done)
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "fresh").trimmed == "start")
}

@Test func neverWritesOnAStaleCopy() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    let copy = try #require(WorkingCopyScanner.read(app))
    try box.commit("c.txt", in: "app")
    let branch = Branch(name: "main", remote: nil, folder: nil, date: Date())

    #expect(GitWriter.switchTo(branch, in: copy) == .changedMeanwhile)
    #expect(GitWriter.create("new", in: copy) == .changedMeanwhile)
}

@Test func willNotLoseAnIgnoredFileWhenSwitching() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // The other branch keeps a file this one ignores, such as the user's own .env.
    try box.write("app/.gitignore", ".env\n")
    try box.git(["add", ".gitignore"], in: "app")
    try box.git(["commit", "-q", "-m", "ignore"], in: "app")
    try box.git(["switch", "-q", "-c", "side"], in: "app")
    try box.write("app/.env", "FROM_SIDE=1\n")
    try box.git(["add", "-f", ".env"], in: "app")
    try box.git(["commit", "-q", "-m", "env"], in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.write("app/.env", "MINE=1\n")
    let copy = try #require(WorkingCopyScanner.read(app))
    let side = try #require(BranchScanner.branches(in: app)?.first { $0.name == "side" })

    guard case .failed = GitWriter.switchTo(side, in: copy) else { Issue.record("switched"); return }
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "main")
    #expect(try String(contentsOf: box.folder("app/.env"), encoding: .utf8) == "MINE=1\n")
}

@Test func willNotLoseAnIgnoredFileWhenFollowingAServerBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    try box.write("app/.gitignore", ".env\n")
    try box.git(["add", ".gitignore"], in: "app")
    try box.git(["commit", "-q", "-m", "ignore"], in: "app")
    try box.git(["push", "-q"], in: "app")
    try box.git(["fetch", "-q"], in: "friend")
    try box.git(["switch", "-q", "-c", "share", "origin/main"], in: "friend")
    try box.write("friend/.env", "FROM_SERVER=1\n")
    try box.git(["add", "-f", ".env"], in: "friend")
    try box.git(["commit", "-q", "-m", "env"], in: "friend")
    try box.git(["push", "-q", "origin", "share"], in: "friend")
    try box.write("app/.env", "MINE=1\n")
    try box.git(["fetch", "-q"], in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    let share = try #require(BranchScanner.branches(in: app)?.first { $0.name == "share" })

    #expect(share.remote == "origin")
    guard case .failed = GitWriter.switchTo(share, in: copy) else { Issue.record("switched"); return }
    #expect(try box.git(["symbolic-ref", "--short", "HEAD"], in: "app").trimmed == "main")
    #expect(try String(contentsOf: box.folder("app/.env"), encoding: .utf8) == "MINE=1\n")
}

@Test func willNotLoseACommitMadeOnNoBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // A commit made while detached: no branch or tag holds it, so a switch would drop it from every list.
    try box.git(["switch", "-q", "--detach"], in: "app")
    try box.commit("here.txt", in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    let main = try #require(BranchScanner.branches(in: app)?.first { $0.name == "main" })
    #expect(copy.branch == nil)

    #expect(GitWriter.switchTo(main, in: copy) == .wouldLoseCommits)
    #expect(try box.git(["rev-parse", "--abbrev-ref", "HEAD"], in: "app").trimmed == "HEAD")
    #expect(try box.git(["rev-parse", "HEAD"], in: "app").trimmed == copy.head)

    // A new branch is the way to keep them.
    #expect(GitWriter.create("keep", in: copy) == .done)
    #expect(try box.git(["rev-parse", "--abbrev-ref", "HEAD"], in: "app").trimmed == "keep")
    #expect(try box.git(["rev-parse", "keep"], in: "app").trimmed == copy.head)
}

@Test func switchesFromDetachedHeadAtTheBranchsOwnCommit() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // Detached at the very commit main points to, which main already holds: nothing can be lost.
    try box.git(["switch", "-q", "--detach", "main"], in: "app")
    let copy = try #require(WorkingCopyScanner.read(app))
    let main = try #require(BranchScanner.branches(in: app)?.first { $0.name == "main" })
    #expect(copy.branch == nil)

    #expect(GitWriter.switchTo(main, in: copy) == .done)
    #expect(try box.git(["rev-parse", "--abbrev-ref", "HEAD"], in: "app").trimmed == "main")
    #expect(try box.git(["rev-parse", "HEAD"], in: "app").trimmed == copy.head)
}

@Test func updateWillNotLoseAnIgnoredFile() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try clone(box)
    // Only this copy ignores .env, so git must not treat it as disposable.
    try box.write("app/.git/info/exclude", ".env\n")
    try box.write("friend/.env", "FROM_SERVER=1\n")
    try box.git(["add", "-f", ".env"], in: "friend")
    try box.git(["commit", "-q", "-m", "env"], in: "friend")
    try box.git(["push", "-q"], in: "friend")
    try box.write("app/.env", "MINE=1\n")
    let copy = try #require(WorkingCopyScanner.read(app))

    guard case .failed = GitWriter.update(copy) else { Issue.record("updated"); return }
    #expect(try box.git(["rev-parse", "HEAD"], in: "app").trimmed == copy.head)
    #expect(try String(contentsOf: box.folder("app/.env"), encoding: .utf8) == "MINE=1\n")
}
