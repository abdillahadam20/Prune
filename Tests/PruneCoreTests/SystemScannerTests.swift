import Testing
@testable import PruneCore

@Test func readsPlausibleSystemUsage() throws {
    let usage = try #require(SystemScanner.usage())
    #expect(usage.memoryUsed > 0 && usage.memoryUsed <= usage.memoryTotal)
    #expect(usage.swapUsed >= 0 && usage.swapUsed <= usage.swapTotal)
    #expect(usage.diskFree > 0 && usage.diskFree < usage.diskTotal)
}

@Test func cpuLoadIsTheBusyShareBetweenTwoReadings() {
    let first = CPUTicks(busy: 100, idle: 900)
    #expect(CPUTicks(busy: 130, idle: 970).load(since: first) == 0.3)
    #expect(first.load(since: first) == nil)
    // The counters start over at 32 bits.
    #expect(CPUTicks(busy: 9, idle: 40).load(since: CPUTicks(busy: .max, idle: .max - 49)) == 0.1)
}

@Test func readsCPUTicks() throws {
    let ticks = try #require(SystemScanner.cpuTicks())
    #expect(ticks.busy > 0 && ticks.idle > 0)
}
