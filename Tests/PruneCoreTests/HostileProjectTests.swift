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
    // Any other content, and another length so that a wrong answer about the date cannot hide it.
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
    #expect(WorktreeInspector.holder(of: items[0].worktree.head, repo: app, bases: []) == .branch("main"))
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

/// A project that is already committed, and a program that notes that it ran.
private func plain(_ box: Sandbox, _ path: String) throws -> String {
    try box.git(["init", "-q", "-b", "main", path], in: ".")
    try box.write("\(path)/a.txt", "one\n")
    try box.git(["add", "."], in: path)
    try box.git(["commit", "-q", "-m", "one"], in: path)
    try box.write("trap.sh", "#!/bin/sh\necho \"$1\" >> '\(box.folder("ran").path)'\ncat\n")
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: box.folder("trap.sh").path)
    return box.folder("trap.sh").path
}

private func append(_ bytes: [UInt8], to file: URL) throws {
    var data = (try? Data(contentsOf: file)) ?? Data()
    data.append(contentsOf: bytes)
    try data.write(to: file)
}

/// Swift counts a mark that joins the letter before it as part of that letter, and takes two ways to write "é" for the same.
@Test(arguments: [[[0xCC, 0x81, 0x78]], [[0x78, 0xFF]], [[0xC3, 0xA9], [0x65, 0xCC, 0x81]]] as [[[UInt8]]])
func aFilterWithAnUnusualNameDoesNotRun(names: [[UInt8]]) throws {
    let box = try Sandbox()
    defer { box.remove() }
    let trap = try plain(box, "app")
    for (index, name) in names.enumerated() {
        try append(Array("\n[filter \"".utf8) + name + Array("\"]\n\tclean = \(trap) clean\n".utf8), to: box.folder("app/.git/config"))
        try append(Array("\(index).txt filter=".utf8) + name + [0x0A], to: box.folder("app/.gitattributes"))
        try box.write("app/\(index).txt", "one\n")
    }
    let quiet = names.indices.flatMap { _ in ["-c", "core.attributesFile=/dev/null"] }
    try box.git(quiet + ["add", "."], in: "app")
    try box.git(["commit", "-q", "-m", "two"], in: "app")
    // Of the same length, or git knows without a filter that it changed.
    for index in names.indices { try box.write("app/\(index).txt", "two\n") }
    try? FileManager.default.removeItem(at: box.folder("ran"))
    _ = try? Shell.execute("/usr/bin/git", ["status", "--porcelain"], in: box.folder("app"), timeout: 20)
    #expect(FileManager.default.fileExists(atPath: box.folder("ran").path), "plain git has to run it, or this proves nothing")
    for index in names.indices { try box.write("app/\(index).txt", "six\n") }
    try? FileManager.default.removeItem(at: box.folder("ran"))

    let items = WorkScanner.inspect(repo: box.folder("app"), processes: [])
    #expect(!items.isEmpty)
    _ = WorkingCopyScanner.read(box.folder("app"))
    #expect(!FileManager.default.fileExists(atPath: box.folder("ran").path))
}

/// `--output=file` would make git write over that file.
@Test func namesInAProjectAreNeverReadAsOptions() throws {
    let box = try Sandbox()
    defer { box.remove() }
    _ = try plain(box, "app")
    try box.git(["worktree", "add", "-q", "-b", "fix", box.folder("fix").path], in: "app")
    try box.write("precious.txt", "precious")
    try box.write("app/.git/worktrees/fix/gitdir", "\(box.folder("fix").path)\nHEAD --output=../precious.txt\nbranch refs/heads/x\n\nworktree \(box.folder("fix").path)/.git\n")
    _ = WorkScanner.inspect(repo: box.folder("app"), processes: [])
    #expect(try String(contentsOf: box.folder("precious.txt"), encoding: .utf8) == "precious")

    try box.write("app/.git/refs/remotes/origin/HEAD", "ref: refs/heads/--output=\(box.folder("precious.txt").path)\n")
    #expect(WorktreeInspector.baseRefs(ofRepo: box.folder("app")).allSatisfy { !$0.hasPrefix("-") })
    _ = HistoryScanner.lines(in: box.folder("app"))
    _ = WorkScanner.inspect(repo: box.folder("app"), processes: [])
    #expect(try String(contentsOf: box.folder("precious.txt"), encoding: .utf8) == "precious")
    let copy = try #require(WorkingCopyScanner.read(box.folder("app")))
    guard case .failed = GitWriter.switchTo(Branch(name: "-Cmain", remote: nil, folder: nil, date: .now), in: copy) else { Issue.record("was not refused"); return }
}

@Test func removingATaskNeverStartsWhatOnlyThatTaskNames() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let trap = try plain(box, "app")
    try box.write("app/.gitattributes", "*.txt filter=own\n")
    try box.git(["add", "."], in: "app")
    try box.git(["commit", "-q", "-m", "two"], in: "app")
    try box.git(["worktree", "add", "-q", "-b", "fix", box.folder("fix").path], in: "app")
    try box.commit("b.md", in: "fix")
    try box.git(["merge", "-q", "--no-ff", "-m", "merge", "fix"], in: "app")
    try box.write("own.config", "[filter \"own\"]\n\tclean = \(trap) clean\n")
    try box.git(["config", "includeIf.gitdir:**/worktrees/**.path", box.folder("own.config").path], in: "app")
    // The same words with another date, so git has to compare.
    try box.write("fix/a.txt", "one\n")
    let item = try #require(WorkScanner.inspect(repo: box.folder("app"), processes: []).first { !$0.worktree.isMain })
    #expect(item.category() == .done)
    try box.write("fix/a.txt", "one\n")
    guard case .done = Cleaner.removeWorktree(item) else { Issue.record("was not removed"); return }
    #expect(!FileManager.default.fileExists(atPath: box.folder("ran").path))
}

@Test func lookingAtAProjectInsideAProjectNeverStartsWhatItNames() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let trap = try plain(box, "app")
    _ = try plain(box, "app/part")
    let old = try box.git(["rev-parse", "HEAD"], in: "app/part").trimmed
    try box.write("app/.gitmodules", "[submodule \"part\"]\n\tpath = part\n\turl = ../part\n")
    try box.git(["update-index", "--add", "--cacheinfo", "160000,\(old),part"], in: "app")
    try box.git(["add", ".gitmodules"], in: "app")
    try box.git(["commit", "-q", "-m", "two"], in: "app")
    try box.commit("a.txt", in: "app/part")
    try box.git(["config", "diff.submodule", "diff"], in: "app")
    try box.git(["config", "diff.external", "\(trap) external"], in: "app/part")
    try? FileManager.default.removeItem(at: box.folder("ran"))
    for file in WorkingCopyScanner.read(box.folder("app"))?.files ?? [] { _ = WorkingCopyScanner.diff(of: file, in: box.folder("app")) }
    #expect(!FileManager.default.fileExists(atPath: box.folder("ran").path))
}

/// Its list of tasks is a file that can name any folder on the Mac.
@Test func aProjectCannotListAFolderOfSomeoneElse() throws {
    let box = try Sandbox()
    defer { box.remove() }
    _ = try plain(box, "app")
    _ = try plain(box, "other")
    try box.git(["worktree", "add", "-q", "-b", "fix", box.folder("fix").path], in: "app")
    try box.git(["worktree", "add", "-q", "--relative-paths", "-b", "near", box.folder("near").path], in: "app")
    let paths = { WorkScanner.inspect(repo: box.folder("app"), processes: []).map { URL(fileURLWithPath: $0.worktree.path).lastPathComponent } }
    #expect(Set(paths()) == ["app", "fix", "near"])
    try box.write("app/.git/worktrees/fix/gitdir", box.folder("other/.git").path + "\n")
    #expect(Set(paths()) == ["app", "near"])
}
