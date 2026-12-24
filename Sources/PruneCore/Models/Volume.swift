import Foundation

/// A disk as Finder shows it, with the room left on it.
public struct Volume: Equatable, Sendable, Identifiable {
    public var url: URL
    public var name: String
    public var isStartup: Bool
    public var free: Int64
    public var total: Int64

    public init(url: URL, name: String, isStartup: Bool, free: Int64, total: Int64) {
        self.url = url
        self.name = name
        self.isStartup = isStartup
        self.free = free
        self.total = total
    }

    public var id: String { url.path }

    public var usedShare: Double {
        guard total > 0 else { return 0 }
        return min(max(Double(total - free) / Double(total), 0), 1)
    }

    /// Less than a tenth is left.
    public var isAlmostFull: Bool { total > 0 && usedShare > 0.9 }
}
