import Foundation
import Testing
@testable import PruneCore

@Test func drawsABranchThatWasMerged() {
    // merge ─ main2 ─ base, with "side" between merge and base.
    let rows = CommitGraph.rows([("merge", ["main2", "side"]), ("side", ["base"]), ("main2", ["base"]), ("base", [])])
    #expect(rows == [
        .init(lane: 0, incoming: [], passing: [], outgoing: [0, 1]),
        .init(lane: 1, incoming: [1], passing: [0], outgoing: [1]),
        .init(lane: 0, incoming: [0], passing: [1], outgoing: [0]),
        .init(lane: 0, incoming: [0, 1], passing: [], outgoing: []),
    ])
}

@Test func readsHistoryOfEveryBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    #expect(HistoryScanner.commits(in: box.folder("app"), limit: 10) == [])

    try box.write("app/[id].txt", "one\ntwo\nthree\n")
    try box.git(["add", "."], in: "app")
    try box.git(["commit", "-q", "-m", "First"], in: "app")
    try box.git(["switch", "-q", "-c", "feat/side"], in: "app")
    try box.git(["mv", "[id].txt", "new name.txt"], in: "app")
    try box.write("app/new name.txt", "one\n2\nthree\n")
    try Data([0, 1, 2, 0]).write(to: box.folder("app/icon.bin"))
    try box.git(["add", "."], in: "app")
    try box.git(["commit", "-q", "-m", "Rename it\n\nBecause the old name\nwas unclear."], in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.git(["merge", "-q", "--no-ff", "-m", "Merge side", "feat/side"], in: "app")
    try box.git(["tag", "v1"], in: "app")

    let repo = box.folder("app")
    let commits = try #require(HistoryScanner.commits(in: repo, limit: 10))
    #expect(commits.map(\.subject) == ["Merge side", "Rename it", "First"])
    #expect(Set(commits[0].refs) == [.init(name: "main", kind: .branch), .init(name: "v1", kind: .tag)])
    #expect(commits[1].refs == [.init(name: "feat/side", kind: .branch)])
    #expect(HistoryScanner.commits(in: repo, limit: 2)?.count == 2)

    let details = try #require(HistoryScanner.details(of: commits[1].hash, in: repo))
    #expect(details.subject == "Rename it" && details.body == "Because the old name\nwas unclear." && details.author == "Test")
    #expect(details.page == nil && !details.isMerge)
    let renamed = try #require(details.files.first { $0.path == "new name.txt" })
    #expect(renamed == .init(path: "new name.txt", oldPath: "[id].txt", added: 1, removed: 1))
    #expect(HistoryScanner.diff(of: renamed, commit: commits[1].hash, in: repo) == [
        .init(kind: .same, text: "one"), .init(kind: .removed, text: "two"),
        .init(kind: .added, text: "2"), .init(kind: .same, text: "three"),
    ])
    let binary = try #require(details.files.first { $0.path == "icon.bin" })
    #expect(binary.added == nil)
    #expect(HistoryScanner.diff(of: binary, commit: commits[1].hash, in: repo) == [])

    // A merge shows what it brought in.
    let merge = try #require(HistoryScanner.details(of: commits[0].hash, in: repo))
    #expect(merge.isMerge && merge.files.count == 2)
}

@Test func holdsBranchesAgainstTheMainOne() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    #expect(HistoryScanner.lines(in: box.folder("app")) == [])
    try box.commit("first", in: "app")
    try box.git(["switch", "-q", "-c", "done"], in: "app")
    try box.commit("done", in: "app")
    try box.git(["switch", "-q", "main"], in: "app")
    try box.git(["merge", "-q", "--no-ff", "-m", "Merge done", "done"], in: "app")
    try box.git(["init", "-q", "--bare", "server"], in: ".")
    try box.git(["remote", "add", "origin", box.folder("server").path], in: "app")
    #expect(HistoryScanner.unpushed(in: box.folder("app")).count == 3)
    try box.git(["push", "-q", "origin", "main"], in: "app")
    try box.git(["switch", "-q", "-c", "feat/side"], in: "app")
    try box.commit("one", in: "app")
    try box.git(["push", "-q", "origin", "feat/side"], in: "app")
    try box.write("app/extra", "x")
    try box.commit("two", in: "app")
    // Bringing main in must not count main's commits as the branch's own.
    try box.git(["switch", "-q", "main"], in: "app")
    try box.commit("later", in: "app")
    try box.git(["switch", "-q", "feat/side"], in: "app")
    try box.git(["merge", "-q", "--no-ff", "-m", "Merge main", "main"], in: "app")

    let repo = box.folder("app")
    let lines = Dictionary(uniqueKeysWithValues: try #require(HistoryScanner.lines(in: repo)).map { ($0.id, $0) })
    #expect(lines.mapValues(\.ahead) == ["main": 0, "done": 0, "feat/side": 3])
    #expect(lines.values.filter(\.isMain).map(\.id) == ["main"])

    let sideLine = try #require(lines["feat/side"])
    let side = try #require(HistoryScanner.commits(of: sideLine, in: repo, limit: 10))
    #expect(side.own.map(\.subject) == ["Merge main", "two", "one"])
    #expect(side.own.map(\.fileCount) == [nil, 2, 1])
    #expect(side.start?.subject == "later")
    // A branch made from this one has its commits too, and what main has is on main.
    try box.git(["branch", "next"], in: "app")
    #expect(HistoryScanner.details(of: side.own[2].hash, in: repo)?.branches == ["feat/side", "next"])
    #expect(HistoryScanner.details(of: try #require(side.start).hash, in: repo)?.branches == ["main"])
    try box.git(["branch", "-D", "next"], in: "app")
    // The main line keeps a merge as one entry.
    let mainLine = try #require(lines["main"])
    let main = try #require(HistoryScanner.commits(of: mainLine, in: repo, limit: 10))
    #expect(main.own.map(\.subject) == ["later", "Merge done", "first"] && main.start == nil)
    // "later" sits on main only on this Mac.
    #expect(HistoryScanner.unpushed(in: repo).count == 3)
}

@Test func findsTheCommitPage() {
    let page = { WebPage(remote: $0)?.commit("abc")?.absoluteString }
    #expect(page("https://github.com/a/b.git") == "https://github.com/a/b/commit/abc")
    #expect(page("https://me:secret@github.com/a/b") == "https://github.com/a/b/commit/abc")
    #expect(page("git@github.com-work:a/b.git") == "https://github.com/a/b/commit/abc")
    #expect(page("git@gitlab.com:group/sub/b.git") == "https://gitlab.com/group/sub/b/-/commit/abc")
    #expect(page("ssh://git@gitlab.example.com:2222/a/b.git") == "https://gitlab.example.com/a/b/-/commit/abc")
    #expect(page("/Volumes/Backup/b.git") == nil)
}
