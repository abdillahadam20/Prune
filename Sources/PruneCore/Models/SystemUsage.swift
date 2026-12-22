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
