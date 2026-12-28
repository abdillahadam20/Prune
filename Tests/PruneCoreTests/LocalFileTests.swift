import Foundation
import Testing
@testable import PruneCore

@Test func saysWhatALocalFileIs() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let write = { (path: String) in
        let place = box.folder("a/" + path)
        try FileManager.default.createDirectory(at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("x".utf8).write(to: place)
    }
    for path in ["site/.output/a", "site/.data/content/contents.sqlite", "app/gen/schemas/a.json", "app/tauri.conf.json",
                 "api/.data/content/contents.sqlite", "api/.data/shop.sqlite", "phone/gen/schemas/a", "phone/gen/android/a", "phone/tauri.conf.json",
                 "other/gen/schemas/a", ".vscode/a", ".claude/worktrees/a/b", "notes/a"] { try write(path) }

    let expected: [(LocalFile.Kind, [String])] = [
        (.rebuilt, ["site/.output/", "site/.data/", "app/gen/"]),
        (.settings, [".env", "api/.env.local", "prod.env", ".dev.vars"]),
        (.key, ["certs/site.pem", "id_rsa"]),
        (.database, ["dev.db", "data/shop.sqlite3", "shop.sqlite-wal"]),
        (.tool, [".vscode/", ".claude/settings.local.json"]),
        (.unknown, ["api/.data/", "phone/gen/", "other/gen/", ".claude/", "notes/", "todo.txt", ".output"]),
    ]
    for (kind, paths) in expected {
        for path in paths { #expect(LocalFileScanner.kind(of: path, in: box.folder("a")) == kind, "\(path)") }
    }
}

/// Knowing what a file is must never make a task count as finished.
@Test func buildFilesStillNeedALook() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.write("app/.gitignore", ".output\n")
    try box.commit("readme", in: "app")
    try box.git(["worktree", "add", "-q", "-b", "feat/a", "../a"], in: "app")
    try box.commit("one", in: "a")
    try box.git(["merge", "-q", "--no-ff", "-m", "merge", "feat/a"], in: "app")
    try FileManager.default.createDirectory(at: box.folder("a/.output"), withIntermediateDirectories: true)
    try box.write("a/.output/index.html")

    let item = try #require(WorkScanner.inspect(repo: box.folder("app")).first { !$0.worktree.isMain })
    #expect(item.category() == .needsCheck)
    #expect(WorkDetailsScanner.details(of: item).localFiles == [LocalFile(path: ".output/", kind: .rebuilt)])
}
