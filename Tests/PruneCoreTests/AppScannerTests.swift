import Foundation
import Testing
@testable import PruneCore

private func node(_ pid: pid_t, parent: pid_t = 1, responsible: pid_t? = nil, _ name: String, _ memory: Int64 = 10) -> AppScanner.Node {
    .init(pid: pid, parent: parent, responsible: responsible ?? pid, name: name, memory: memory)
}

@Test func countsHelpersTowardsTheirApp() {
    let loads = AppScanner.loads(of: [10, 20], among: [
        node(10, "Browser", 100), node(11, parent: 10, "Helper", 30), node(12, parent: 11, "Helper", 5),
        node(13, responsible: 10, "WebContent", 7),
        // An app started by another app keeps its own memory.
        node(20, parent: 10, responsible: 10, "Editor", 50),
        node(99, "daemon", 1000),
    ])
    #expect(loads[10]?.memory == 142)
    #expect(loads[20]?.memory == 50)
    #expect(loads.count == 2)
    #expect(loads[10]?.program == nil)
}

@Test func noticesProgramsRunningInATerminal() {
    let idle = [node(10, "Terminal"), node(11, parent: 10, "login"), node(12, parent: 11, "zsh"), node(13, parent: 12, "gitstatusd")]
    #expect(AppScanner.loads(of: [10], among: idle)[10]?.program == nil)
    let server = idle + [node(14, parent: 12, "node")]
    #expect(AppScanner.loads(of: [10], among: server)[10]?.program == "node")
    let claude = [node(15, parent: 10, "claude")] + server
    #expect(AppScanner.loads(of: [10], among: claude)[10]?.program == "claude")
}

@Test func namesTheProgramThatUsesAnApp() {
    let nodes = [node(1, parent: 0, "launchd"), node(10, "Terminal"), node(11, parent: 10, "zsh"), node(12, parent: 11, "claude"),
                 node(20, parent: 12, "server"), node(21, parent: 20, "server"), node(30, "Paint"), node(31, parent: 30, "Helper"), node(40, parent: 11, "tool")]
    let program = { (parts: Set<pid_t>) in AppScanner.program(using: parts, among: nodes) { $0 == 10 ? "/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal" : nil } }
    #expect(program([20, 21]) == "Claude Code")
    #expect(program([40]) == "Terminal")
    // The app itself is open too, or its own helper is still closing.
    #expect(program([30, 31]) == nil && program([20, 30]) == nil && program([99]) == nil)
}

@Test func measuresThisProcess() throws {
    let own = try #require(AppScanner.nodes().first { $0.pid == getpid() })
    #expect(own.memory > 1_000_000 && own.parent == getppid())
}

@Test func neverQuitsFinderOrAReusedPid() async {
    let stale = OpenApp(pid: getpid(), bundleID: "com.example.gone", name: "Gone", launchedAt: .distantPast, memory: 1)
    #expect(await AppQuitter.quit(stale) == .skipped(.alreadyClosed))
    #expect(AppScanner.isOffLimits(pid: 1, bundleID: "com.apple.finder"))
    #expect(AppScanner.isOffLimits(pid: getpid(), bundleID: nil))
}

@Test func countsOnlyWhatIsInMemory() throws {
    let own = try #require(AppScanner.nodes().first { $0.pid == getpid() })
    #expect(own.inMemory > 0 && own.inMemory <= own.memory && own.startedAt > 0)
    var parked = node(11, parent: 10, "Helper", 30)
    parked.inMemory = 4
    let load = AppScanner.loads(of: [10], among: [node(10, "Browser", 100), parked])[10]
    #expect(load?.memory == 130 && load?.inMemory == 4)
}

@Test func countsOnlyHelpersThatReallyEnded() async throws {
    let programs = try (0..<2).map { _ in try Process.run(URL(fileURLWithPath: "/bin/sleep"), arguments: ["600"]) }
    defer { programs[1].terminate() }
    var nodes = AppScanner.nodes().filter { node in programs.contains { $0.processIdentifier == node.pid } }
    #expect(nodes.count == 2 && nodes.allSatisfy(AppScanner.isAlive))
    for index in nodes.indices { nodes[index].inMemory = nodes[index].pid == programs[0].processIdentifier ? 5 : 70 }
    programs[0].terminate()
    programs[0].waitUntilExit()
    let result = await AppQuitter.settle(nodes, patience: .milliseconds(300))
    #expect(result.freed == 5 && result.stillRunning == 1)
    // The same pid, but started at another moment.
    var reused = try #require(nodes.first { $0.pid == programs[1].processIdentifier })
    reused.startedAt += 1
    #expect(!AppScanner.isAlive(reused))
}

@Test func saysWhenMemoryDidNotComeBack() {
    let usage = { (used: Int64) in SystemUsage(memoryUsed: used, memoryTotal: 100, swapUsed: 0, swapTotal: 0, diskFree: 1, diskTotal: 2) }
    #expect(UsageChange(before: usage(90), after: usage(80)).fellShort(of: 30))
    #expect(!UsageChange(before: usage(90), after: usage(70)).fellShort(of: 30))
    #expect(!UsageChange(before: usage(90), after: usage(95)).fellShort(of: 0))
}
