import Foundation

/// An app with a Dock icon that is open right now.
public struct OpenApp: Equatable, Sendable {
    public var pid: pid_t
    public var bundleID: String?
    public var name: String
    public var launchedAt: Date?
    /// The app plus every helper it started, counted like the Memory column in Activity Monitor.
    public var memory: Int64
    /// The part of `memory` that is in the Mac's memory right now. The rest is compressed or in swap,
    /// so quitting the app does not free that much memory.
    public var inMemory: Int64
    /// A program running in one of the app's terminals; quitting the app would kill it.
    public var program: String?

    public init(pid: pid_t, bundleID: String?, name: String, launchedAt: Date?, memory: Int64, inMemory: Int64? = nil, program: String? = nil) {
        self.pid = pid
        self.bundleID = bundleID
        self.name = name
        self.launchedAt = launchedAt
        self.memory = memory
        self.inMemory = inMemory ?? memory
        self.program = program
    }
}
