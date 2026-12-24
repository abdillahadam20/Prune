import AppKit
import Observation
import PruneCore

/// Looking for a newer Prune: once a day by itself unless turned off, and on a click. Installing always takes a click.
@MainActor
@Observable
final class UpdateState {
    enum Step: Equatable {
        case idle, checking, newest
        case found(AppUpdate)
        case installing(AppUpdate)
        case failed(AppUpdater.Problem)
    }

    private(set) var step = Step.idle
    /// The question whether to install what was found.
    var isAsking = false

    /// Nil under `swift run`, where there is no app to replace.
    let version = Bundle.main.bundleIdentifier == nil ? nil : Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String

    /// On from the start; the Prune menu turns it off.
    var checksDaily = UserDefaults.standard.object(forKey: "checksForUpdates") as? Bool ?? true {
        didSet { UserDefaults.standard.set(checksDaily, forKey: "checksForUpdates") }
    }

    /// Only makes the button appear. No dialog, and no word about a check that failed.
    func watch() async {
        while !Task.isCancelled {
            var hasFailed = false
            if checksDaily, let version, step == .idle || step == .newest {
                do {
                    if let update = try await AppUpdater.check(current: version), step == .idle || step == .newest { step = .found(update) }
                } catch { hasFailed = true }
            }
            // A Mac that was offline for a moment should not wait a whole day.
            try? await Task.sleep(for: .seconds(hasFailed ? 15 * 60 : 24 * 60 * 60))
        }
    }

    var isBusy: Bool {
        switch step {
        case .checking, .installing: true
        default: false
        }
    }

    func check() async {
        guard let version, !isBusy else { return }
        // Already found: only the question is left.
        if case .found = step { isAsking = true; return }
        step = .checking
        do throws(AppUpdater.Problem) {
            guard let update = try await AppUpdater.check(current: version) else { step = .newest; return }
            step = .found(update)
            isAsking = true
        } catch { step = .failed(error) }
    }

    /// Ends with Prune closing and opening again, but never in the middle of `isWorking`.
    func install(while isWorking: @MainActor () -> Bool) async {
        guard case .found(let update) = step else { return }
        step = .installing(update)
        let app = Bundle.main.bundleURL
        do throws(AppUpdater.Problem) { try await AppUpdater.install(update, over: app) } catch { step = .failed(error); return }
        while isWorking() { try? await Task.sleep(for: .milliseconds(300)) }
        reopen(app)
    }

    private func reopen(_ app: URL) {
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Opening it while this one still runs would only bring this one to the front.
        helper.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"",
                            "sh", String(ProcessInfo.processInfo.processIdentifier), app.path]
        try? helper.run()
        NSApplication.shared.terminate(nil)
        // An open dialog can hold a normal quit back.
        Task { try? await Task.sleep(for: .seconds(2)); exit(0) }
    }
}

extension AppUpdater.Problem {
    var text: String {
        switch self {
        case .offline: tr("No connection. Check your internet, then try again.", "Tidak ada koneksi. Cek internet kamu, lalu coba lagi.")
        case .noAnswer: tr("GitHub did not say what the newest version is. Try again later.", "GitHub tidak memberi tahu versi terbarunya. Coba lagi nanti.")
        case .damaged: tr("The download did not match the release, so nothing was changed.", "Unduhannya tidak cocok dengan rilisnya, jadi tidak ada yang diubah.")
        case .notInstalled: tr("Move Prune to Applications first, then try again.", "Pindahkan Prune ke Applications dulu, lalu coba lagi.")
        case .notPermitted: tr("macOS did not let Prune replace itself. Download it by hand.", "macOS tidak mengizinkan Prune mengganti dirinya. Unduh manual.")
        }
    }
}
