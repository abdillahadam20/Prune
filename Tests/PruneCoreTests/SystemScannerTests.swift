import Testing
@testable import PruneCore

@Test func readsPlausibleSystemUsage() throws {
    let usage = try #require(SystemScanner.usage())
    #expect(usage.memoryUsed > 0 && usage.memoryUsed <= usage.memoryTotal)
    #expect(usage.swapUsed >= 0 && usage.swapUsed <= usage.swapTotal)
    #expect(usage.diskFree > 0 && usage.diskFree < usage.diskTotal)
}
