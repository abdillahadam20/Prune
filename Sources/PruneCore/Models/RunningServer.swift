import Foundation

/// A program that waits for visitors on a port, such as a dev server, and works inside a project.
public struct RunningServer: Equatable, Sendable, Identifiable {
    public var pid: Int32
    public var name: String
    public var folder: String
    public var ports: [Int]
    /// Also tells it from a later program with the same pid.
    public var startedAt: Date
    public var memory: Int64
    /// What it is, such as Next.js. Nil when Prune does not know it.
    public var kind: String?
    public var starter: Starter?

    /// Nil when that program is closed.
    public enum Starter: Sendable { case claude, terminal }

    /// It makes a port of this computer reachable from the internet.
    public var isTunnel: Bool { kind == "ngrok" || kind == "cloudflared" }

    public var id: String { "\(pid):\(startedAt.timeIntervalSince1970)" }

    public init(pid: Int32, name: String, folder: String, ports: [Int], startedAt: Date, memory: Int64, kind: String? = nil, starter: Starter? = nil) {
        self.pid = pid
        self.name = name
        self.folder = folder
        self.ports = ports
        self.startedAt = startedAt
        self.memory = memory
        self.kind = kind
        self.starter = starter
    }
}
