import Darwin
import Foundation

/// Call it only from the dialog that named the server, after the user confirmed.
public enum ServerStopper {
    /// Asks it to end. Never forced: what does not listen stays.
    public static func stop(_ server: RunningServer, patience: Duration = .seconds(10), settling: Duration = .seconds(2)) async -> ActionOutcome {
        // A pid can be reused, so everything else has to match too.
        guard let now = ServerScanner.server(pid: server.pid), isSame(now, server) else { return .skipped(.alreadyClosed) }
        guard kill(server.pid, SIGTERM) == 0 else { return .failed(.notPermitted) }

        let deadline = ContinuousClock.now + patience
        while let now = ServerScanner.server(pid: server.pid), isSame(now, server) {
            guard ContinuousClock.now < deadline else { return .skipped(.stillOpen) }
            try? await Task.sleep(for: .milliseconds(200))
        }
        // Some tools start their server again as soon as it ends.
        try? await Task.sleep(for: settling)
        let isBack = ServerScanner.scan(ProcessScanner.all(), in: [server.folder]).contains { !Set($0.ports).isDisjoint(with: server.ports) }
        return isBack ? .failed(.startedAgain) : .done(freed: now.memory, note: nil)
    }

    private static func isSame(_ one: RunningServer, _ other: RunningServer) -> Bool {
        one.startedAt == other.startedAt && one.name == other.name && one.folder == other.folder && !Set(one.ports).isDisjoint(with: other.ports)
    }
}
