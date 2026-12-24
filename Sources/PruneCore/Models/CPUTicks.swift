/// Processor time since the Mac started, over all cores. One reading says little; two of them give the load.
public struct CPUTicks: Equatable, Sendable {
    public var busy: UInt32
    public var idle: UInt32

    public init(busy: UInt32, idle: UInt32) {
        self.busy = busy
        self.idle = idle
    }

    /// How much of the time since the earlier reading was used, from 0 to 1. Nil when no time went by.
    public func load(since earlier: CPUTicks) -> Double? {
        // The kernel's counters are 32 bits and start over, which the wrapping subtraction handles.
        let busy = Double(busy &- earlier.busy), idle = Double(idle &- earlier.idle)
        return busy + idle > 0 ? busy / (busy + idle) : nil
    }
}
