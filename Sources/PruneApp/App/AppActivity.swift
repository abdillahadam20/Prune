import AppKit

/// Remembers when each app was last in front. macOS keeps no such record, so it starts with Prune itself.
@MainActor
final class AppActivity {
    static let idleAfter: TimeInterval = 30 * 60

    private let startedAt = Date()
    private var lastUsed: [pid_t: Date] = [:]
    private var tokens: [NSObjectProtocol] = []

    init() {
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didDeactivateApplicationNotification] {
            tokens.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                guard let pid = app?.processIdentifier else { return }
                MainActor.assumeIsolated { self?.lastUsed[pid] = Date() }
            })
        }
        if let front = NSWorkspace.shared.frontmostApplication { lastUsed[front.processIdentifier] = startedAt }
    }

    func isInFront(_ pid: pid_t) -> Bool { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }

    /// Nil when the app has not been in front since Prune opened.
    func lastUse(of pid: pid_t) -> Date? { lastUsed[pid] }

    /// At least this long without use; never more than Prune has actually watched.
    func idleTime(of pid: pid_t, launchedAt: Date?, now: Date = Date()) -> TimeInterval {
        if isInFront(pid) { return 0 }
        return now.timeIntervalSince(max(lastUsed[pid] ?? startedAt, launchedAt ?? startedAt, startedAt))
    }
}
