/// Read before a plan ran and again after it.
public struct UsageChange: Equatable, Sendable {
    public var before: SystemUsage
    public var after: SystemUsage

    public init(before: SystemUsage, after: SystemUsage) {
        self.before = before
        self.after = after
    }

    /// Memory dropped by less than half of what the closed apps held in it.
    public func fellShort(of freed: Int64) -> Bool { freed > 0 && before.memoryUsed - after.memoryUsed < freed / 2 }
}

/// One reading of memory, swap and the startup disk, in bytes.
public struct SystemUsage: Equatable, Sendable {
    public var memoryUsed: Int64
    public var memoryTotal: Int64
    public var swapUsed: Int64
    public var swapTotal: Int64
    public var diskFree: Int64
    public var diskTotal: Int64

    public init(memoryUsed: Int64, memoryTotal: Int64, swapUsed: Int64, swapTotal: Int64, diskFree: Int64, diskTotal: Int64) {
        self.memoryUsed = memoryUsed
        self.memoryTotal = memoryTotal
        self.swapUsed = swapUsed
        self.swapTotal = swapTotal
        self.diskFree = diskFree
        self.diskTotal = diskTotal
    }
}
