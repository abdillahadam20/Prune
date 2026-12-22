import Foundation
import Testing
@testable import PruneCore

@Test func readsWhatATaskChanged() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.commit("readme", in: "app")
    try box.git(["worktree", "add", "-q", "-b", "feat/a", "../a"], in: "app")
    try box.commit("one", in: "a")
    try box.commit("two", in: "a")
    try box.write("a/new file.txt")
    try FileManager.default.removeItem(at: box.folder("a/one"))
    let find = { WorkScanner.inspect(repo: box.folder("app")).first { !$0.worktree.isMain } }

    var details = WorkDetailsScanner.details(of: try #require(find()))
    #expect(details.commits.count == 2)
    #expect(Set((details.files ?? []).map(\.path)) == ["new file.txt", "one"])
    #expect(details.files?.first { $0.path == "one" }?.kind == .deleted)
    #expect(details.createdAt != nil)

    // Merged work still shows its own commits, and none of main's.
    try box.git(["merge", "-q", "--no-ff", "-m", "merge", "feat/a"], in: "app")
    details = WorkDetailsScanner.details(of: try #require(find()))
    #expect(details.commits.count == 2)
}

@Test func readsRenamesInStatus() {
    let files = WorkDetailsScanner.parse(status: "R  new.swift\0old.swift\0 M b.swift\0?? c d.txt\0")
    #expect(files.map(\.path) == ["new.swift", "b.swift", "c d.txt"])
    #expect(files.map(\.kind) == [.changed, .changed, .added])
}
