/// One number, 0 to 100, for how much room the Mac has left to work with.
public struct HealthScore: Equatable, Sendable {
    public enum Level: Sendable { case troubled, untidy, healthy }
    public enum Problem: Sendable { case disk, swap, memory }

    public static let untidyFrom = 50
    public static let healthyFrom = 80

    public let value: Int
    /// Biggest cost first; only those that cost 5 points or more.
    public let problems: [Problem]

    public var level: Level {
        value >= Self.healthyFrom ? .healthy : value >= Self.untidyFrom ? .untidy : .troubled
    }

    public init(_ usage: SystemUsage) {
        func share(_ part: Int64, _ whole: Int64) -> Double { whole > 0 ? Double(part) / Double(whole) : 0 }
        func ramp(_ x: Double, _ from: Double, _ to: Double) -> Double { min(max((x - from) / (to - from), 0), 1) }

        // Free disk: no cost from 20% up, 25 points at 5%, 60 when full.
        let free = share(usage.diskFree, usage.diskTotal)
        let disk = 25 * ramp(free, 0.20, 0.05) + 35 * ramp(free, 0.05, 0)
        // Swap: up to 15 points once it is as large as the memory itself.
        let swap = 15 * ramp(share(usage.swapUsed, usage.memoryTotal), 0.10, 1)
        // Memory: a full-looking Mac is normal, so only the last 15% costs, up to 20.
        let memory = 20 * ramp(share(usage.memoryUsed, usage.memoryTotal), 0.85, 1)

        value = Int((100 - disk - swap - memory).rounded())
        problems = [(Problem.disk, disk), (.swap, swap), (.memory, memory)]
            .filter { $0.1 >= 5 }.sorted { $0.1 > $1.1 }.map(\.0)
    }
}
