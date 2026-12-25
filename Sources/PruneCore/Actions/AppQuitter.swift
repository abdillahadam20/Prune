import AppKit
import Darwin

/// Call it only from the Plan, after the user confirmed.
public enum AppQuitter {
    /// Asks the app to quit, exactly like Cmd-Q. It may still ask about unsaved files; it is never forced.
    public static func quit(_ app: OpenApp, patience: Duration = .seconds(20)) async -> ActionOutcome {
        // A pid can be reused, so everything else has to match too.
        guard let running = NSRunningApplication(processIdentifier: app.pid), !running.isTerminated,
              running.bundleIdentifier == app.bundleID, running.launchDate == app.launchedAt,
              AppScanner.name(of: running) == app.name
        else { return .skipped(.alreadyClosed) }
        guard !AppScanner.isOffLimits(pid: app.pid, bundleID: app.bundleID) else { return .skipped(.offLimits) }

        let load = AppScanner.loads(of: [app.pid], among: AppScanner.nodes())[app.pid]
        if load?.program != nil { return .skipped(.programRunning) }
        guard running.terminate() else { return .failed(.notResponding) }

        let deadline = ContinuousClock.now + patience
        while ContinuousClock.now < deadline {
            // isTerminated only updates with a main run loop, so ask the kernel.
            if kill(app.pid, 0) == -1, errno == ESRCH {
                let (freed, helpers) = await settle(load?.nodes ?? [])
                return .done(freed: freed, note: helpers > 0 ? .helpersRunning(helpers) : nil)
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return .skipped(.stillOpen)
    }

    /// Gives the app's helpers a moment to end too. Only what really ended counts as freed.
    static func settle(_ nodes: [AppScanner.Node], patience: Duration = .seconds(5)) async -> (freed: Int64, stillRunning: Int) {
        let deadline = ContinuousClock.now + patience
        var alive = nodes.filter(AppScanner.isAlive)
        while !alive.isEmpty, ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(200))
            alive = alive.filter(AppScanner.isAlive)
        }
        let left = Set(alive.map(\.pid))
        return (nodes.reduce(0) { left.contains($1.pid) ? $0 : $0 + $1.inMemory }, alive.count)
    }

    /// Asks everything the app has open to quit, also what sits in the menu bar. Returns why it is still there, or nil.
    /// Never forced: an app that waits for an answer stays, and so does a part that another program started.
    /// Such a part rarely ends by itself, so it gets less time.
    static func quitAll(of app: URL, patience: Duration = .seconds(30), patienceWithOthers: Duration = .seconds(3)) async -> ActionOutcome.Reason? {
        let open = NSWorkspace.shared.runningApplications.filter { running in
            running.activationPolicy != .prohibited && running.executableURL.map { InstalledAppScanner.isRunning($0.path, of: app) } == true
        }
        guard !open.contains(where: { AppScanner.isOffLimits(pid: $0.processIdentifier, bundleID: $0.bundleIdentifier) }) else { return .offLimits }
        let loads = AppScanner.loads(of: Set(open.map(\.processIdentifier)), among: AppScanner.nodes())
        guard loads.values.allSatisfy({ $0.program == nil }) else { return .programRunning }
        for running in open { running.terminate() }

        let start = ContinuousClock.now, deadline = start + patience
        while true {
            let parts = ProcessScanner.pids().filter { ProcessScanner.path(of: $0).map { InstalledAppScanner.isRunning($0, of: app) } == true }
            if parts.isEmpty { return nil }
            if ContinuousClock.now >= start + min(patienceWithOthers, patience), let program = AppScanner.program(using: Set(parts)) { return .usedBy(program) }
            guard ContinuousClock.now < deadline else {
                return open.contains { kill($0.processIdentifier, 0) == 0 } ? .stillOpen : .stillRunning
            }
            try? await Task.sleep(for: .milliseconds(200))
        }
    }
}
