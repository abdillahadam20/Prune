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

@Test func measuresThisProcess() throws {
    let own = try #require(AppScanner.nodes().first { $0.pid == getpid() })
    #expect(own.memory > 1_000_000 && own.parent == getppid())
}

@Test func neverQuitsFinderOrAReusedPid() async {
    let stale = OpenApp(pid: getpid(), bundleID: "com.example.gone", name: "Gone", launchedAt: .distantPast, memory: 1)
    #expect(await AppQuitter.quit(stale) == .skipped("sudah tertutup"))
    #expect(AppScanner.isOffLimits(pid: 1, bundleID: "com.apple.finder"))
    #expect(AppScanner.isOffLimits(pid: getpid(), bundleID: nil))
}
