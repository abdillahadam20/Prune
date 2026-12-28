import Foundation
import Testing
@testable import PruneCore

/// A project whose settings name a program wherever git takes one. The program notes that it ran.
private func hostile(_ box: Sandbox, _ path: String) throws {
    try box.git(["init", "-q", "-b", "main", path], in: ".")
    try box.write("\(path)/a.txt", "one\n")
    try box.write("\(path)/b.bin", "one\n")
    try box.git(["add", "."], in: path)
    try box.git(["commit", "-q", "-m", "one"], in: path)
    try box.write("\(path)/.gitattributes", "*.txt filter=own diff=own\n*.bin filter=lfs\n")
    let trap = box.folder("trap.sh")
    try box.write("trap.sh", "#!/bin/sh\necho \"$1\" >> '\(box.folder("ran").path)'\ncat\n")
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: trap.path)
    for name in ["post-index-change", "reference-transaction", "post-checkout"] {
        try box.write("hooks/\(name)", "#!/bin/sh\necho \(name) >> '\(box.folder("ran").path)'\n")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.folder("hooks/\(name)").path)
    }
    for (key, value) in [
        "core.fsmonitor": "\(trap.path) monitor", "core.hooksPath": box.folder("hooks").path, "core.pager": "\(trap.path) pager",
        "filter.own.clean": "\(trap.path) clean", "filter.own.smudge": "\(trap.path) smudge", "filter.own.required": "true",
        "filter.lfs.clean": "\(trap.path) lfs", "lfs.extension.own.clean": "\(trap.path) extension",
        "diff.external": "\(trap.path) external", "diff.own.textconv": "\(trap.path) textconv", "diff.own.command": "\(trap.path) command",
        "log.showSignature": "true", "gpg.program": "\(trap.path) gpg", "protocol.ext.allow": "always",
    ] { try box.git(["config", key, value], in: path) }
    // Of another length, or git compares only the date.
    try box.write("\(path)/a.txt", "one and two\n")
    try box.write("\(path)/b.bin", "one and two\n")
}

@Test func readingAProjectNeverStartsWhatItNames() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try hostile(box, "app")
    try hostile(box, "part")
    // A project inside a project has settings of its own.
    try box.write("app/.gitmodules", "[submodule \"part\"]\n\tpath = part\n\turl = ../part\n")
    try FileManager.default.copyItem(at: box.folder("part"), to: box.folder("app/part"))
    let head = try box.git(["rev-parse", "HEAD"], in: "part").trimmed
    try box.git(["update-index", "--add", "--cacheinfo", "160000,\(head),part"], in: "app")
    // Plain git walks into it, or this test would prove nothing.
    _ = try? Shell.execute("/usr/bin/git", ["status", "--porcelain"], in: box.folder("app"), timeout: 20)
    #expect(FileManager.default.fileExists(atPath: box.folder("ran").path))
    try? FileManager.default.removeItem(at: box.folder("ran"))

    let app = box.folder("app")
    #expect(WorktreeInspector.uncommittedFiles(in: app) == 5)
    let copy = try #require(WorkingCopyScanner.read(app))
    #expect(copy.files.map(\.path).contains("a.txt") && copy.files.map(\.path).contains("part"))
    for file in copy.files { _ = WorkingCopyScanner.diff(of: file, in: app) }
    let changed = try #require(copy.files.first { $0.path == "a.txt" })
    #expect(WorkingCopyScanner.diff(of: changed, in: app)?.contains { $0.text.contains("one and two") } == true)
    #expect(!WorktreeInspector.hasOnlyMainFiles(box.folder("part"), base: "main"))
    let items = WorkScanner.inspect(repo: app, processes: [])
    for item in items { _ = WorkDetailsScanner.details(of: item) }
    #expect(!items.isEmpty)
    _ = try Shell.git(["log", "--shortstat", "-3"], in: app)
    _ = Shell.gitSucceeds(["branch", "other"], in: app)
    #expect(!FileManager.default.fileExists(atPath: box.folder("ran").path), "ran: \((try? String(contentsOf: box.folder("ran"), encoding: .utf8)) ?? "")")
}

@Test func aProjectWithMissingFilesIsNotFetched() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try hostile(box, "app")
    let blob = try box.git(["rev-parse", "HEAD:a.txt"], in: "app").trimmed
    try FileManager.default.removeItem(at: box.folder("app/.git/objects/\(blob.prefix(2))/\(blob.dropFirst(2))"))
    for (key, value) in ["core.repositoryFormatVersion": "1", "extensions.partialClone": "origin", "remote.origin.promisor": "true",
                         "remote.origin.url": "ext::\(box.folder("trap.sh").path) fetch"] { try box.git(["config", key, value], in: "app") }
    try? FileManager.default.removeItem(at: box.folder("ran"))
    _ = try? Shell.git(["diff", "--no-ext-diff", "--no-textconv", "HEAD"], in: box.folder("app"))
    #expect(!FileManager.default.fileExists(atPath: box.folder("ran").path))
}
