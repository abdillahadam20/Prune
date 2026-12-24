/// What kind of Mac this is. Nil where macOS does not say. Without a serial number or anything about the network.
public struct DeviceInfo: Equatable, Sendable {
    /// "Mac mini (M1, 2020)", or the short name such as "Macmini8,1".
    public var model: String?
    public var chip: String?
    public var memory: Int64
    /// "macOS 15.2"
    public var system: String

    public init(model: String?, chip: String?, memory: Int64, system: String) {
        self.model = model
        self.chip = chip
        self.memory = memory
        self.system = system
    }
}

/// What a disk says about itself (SMART).
public enum DiskHealth: Equatable, Sendable {
    case good, failing
}
