import Darwin
import Foundation
import Testing
@testable import PruneCore

/// As macOS names it: the temporary folder is a link.
private func real(_ folder: URL) -> URL { URL(fileURLWithPath: folder.path.withCString { realpath($0, nil).map { path in defer { free(path) }; return String(cString: path) } } ?? folder.path) }

/// macOS's own nc, waiting on a port in the given folder. It serves nobody.
private func listen(in folder: URL, port: Int, script: String? = nil) throws -> Process {
    let program = Process()
    program.executableURL = URL(fileURLWithPath: script == nil ? "/usr/bin/nc" : "/bin/sh")
    program.arguments = script.map { ["-c", $0] } ?? ["-lk", "127.0.0.1", "\(port)"]
    program.currentDirectoryURL = folder
    program.standardInput = Pipe()
    // Or the test run would wait for whatever is left over.
    program.standardOutput = FileHandle.nullDevice
    program.standardError = FileHandle.nullDevice
    try program.run()
    return program
}

private func found(_ port: Int, in folder: URL) async -> RunningServer? {
    let folder = real(folder)
    for _ in 0..<50 {
        if let server = ServerScanner.scan(ProcessScanner.all(), in: [folder.path]).first(where: { $0.ports == [port] }) { return server }
        try? await Task.sleep(for: .milliseconds(100))
    }
    return nil
}

@Test func findsAndStopsAServer() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("app/web/index.html")
    let port = Int.random(in: 20_000..<30_000)
    let before = Date()
    let program = try listen(in: box.folder("app/web"), port: port)
    let after = Date()
    defer { program.terminate() }
    let server = try #require(await found(port, in: box.folder("app")))
    #expect(server.pid == program.processIdentifier && server.name == "nc" && server.memory > 0)
    // Not held against now: on a busy computer the scan itself can take a minute.
    #expect(server.startedAt > before.addingTimeInterval(-2) && server.startedAt < after.addingTimeInterval(2))
    #expect(ServerScanner.scan(ProcessScanner.all(), in: [real(box.root).path + "/ap"]).isEmpty)

    // Another program with the same pid is not the one the user saw.
    var other = server
    other.startedAt = server.startedAt.addingTimeInterval(-60)
    #expect(await ServerStopper.stop(other) == .skipped(.alreadyClosed))
    #expect(program.isRunning)

    #expect(await ServerStopper.stop(server, settling: .milliseconds(100)) == .done(freed: server.memory, note: nil))
    #expect(await ServerStopper.stop(server) == .skipped(.alreadyClosed))
}

@Test func neverForcesAServer() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("app/a")
    let port = Int.random(in: 30_000..<40_000)
    // Starts again whenever it ends, like a tool that watches files.
    let program = try listen(in: box.folder("app"), port: port, script: "for i in 1 2; do /usr/bin/nc -lk 127.0.0.1 \(port) & wait $!; done")
    defer { program.terminate() }
    let server = try #require(await found(port, in: box.folder("app")))
    #expect(await ServerStopper.stop(server, settling: .seconds(3)) == .failed(.startedAgain))
    // The second one is the last.
    if let left = await found(port, in: box.folder("app")) { kill(left.pid, SIGTERM) }
}

@Test func givesAServerToTheInnermostWorktree() {
    let server = RunningServer(pid: 1, name: "node", folder: "/r/app/.claude/worktrees/one/web", ports: [3000], startedAt: .now, memory: 0)
    let folders = ["/r/app", "/r/app/.claude/worktrees/one", "/r/app/.claude/worktrees/on"]
    #expect(folders.map { ServerScanner.servers(in: $0, among: [server], folders: folders).count } == [0, 1, 0])
}

@Test func namesTheProgramThatMatters() {
    let stat = RunningProcess(name: "stat", folder: "/r/w", isHelper: true), shell = RunningProcess(name: "zsh", folder: "/r/w"), node = RunningProcess(name: "node", folder: "/r/w/web")
    #expect(ProcessScanner.main(in: "/r/w", among: [stat, shell, node]) == "node")
    #expect(ProcessScanner.main(in: "/r/w", among: [stat, shell]) == "zsh")
    // Still in use, even when it is only a small tool.
    #expect(ProcessScanner.main(in: "/r/w", among: [stat]) == "stat")
}

@Test func saysWhatAServerIs() {
    func kind(_ words: String...) -> String? { ServerKind.name(for: words) }
    #expect(kind("next-server (v16.1.6)", "", "") == "Next.js")
    #expect(kind("node", "/r/node_modules/.bin/vite", "--port", "3000") == "Vite")
    #expect(kind("node", "--inspect", "/r/node_modules/.pnpm/astro@5/node_modules/astro/dist/cli.mjs") == "Astro")
    #expect(kind("/x/Python", "-m", "http.server", "8931") == "Python http.server")
    #expect(kind("/usr/bin/python3", "manage.py", "runserver") == "Django")
    #expect(kind("/private/var/T/go-build12/b001/exe/api") == "Go")
    #expect(kind("ngrok", "http", "80") == "ngrok")
    // Only the program and its script count, not what the user passes on.
    #expect(kind("node", "server.js", "vite") == nil && kind("node") == nil && kind("node", "-m") == nil && kind() == nil)
}

@Test func neverReadsTheEnvironment() {
    func bytes(_ count: UInt8, _ text: String) -> ArraySlice<UInt8> { ([count, 0, 0, 0] + Array(text.utf8))[...] }
    #expect(ServerKind.arguments(in: bytes(2, "/bin/node\0\0\0node\0a.js\0TOKEN=secret\0")) == ["node", "a.js"])
    #expect(ServerKind.arguments(in: bytes(200, "")) == [] && ServerKind.arguments(in: [1, 0]) == [])
}
