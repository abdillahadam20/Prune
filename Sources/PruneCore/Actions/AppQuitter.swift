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
        else { return .skipped("sudah tertutup") }
        guard !AppScanner.isOffLimits(pid: app.pid, bundleID: app.bundleID) else { return .skipped("tidak boleh ditutup") }

        let load = AppScanner.loads(of: [app.pid], among: AppScanner.nodes())[app.pid]
        if load?.program != nil { return .skipped("ada program berjalan di dalamnya") }
        guard running.terminate() else { return .failed("app tidak merespons") }

        let deadline = ContinuousClock.now + patience
        while ContinuousClock.now < deadline {
            // isTerminated only updates with a main run loop, so ask the kernel.
            if kill(app.pid, 0) == -1, errno == ESRCH { return .done(freed: load?.memory ?? app.memory, note: nil) }
            try? await Task.sleep(for: .milliseconds(200))
        }
        return .skipped("masih terbuka, mungkin menunggu jawaban kamu")
    }
}
