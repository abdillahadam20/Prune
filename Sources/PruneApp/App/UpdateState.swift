import AppKit
import Observation
import PruneCore

/// Looking for a newer Prune: once a day by itself unless turned off, and on a click.
/// Fixes install themselves while nobody is looking, unless turned off. Anything bigger takes a click.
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

    var installsFixes = UserDefaults.standard.object(forKey: "installsFixes") as? Bool ?? true {
        didSet { UserDefaults.standard.set(installsFixes, forKey: "installsFixes") }
    }

    /// After an update: what is new, and how to support Prune.
    var showsNews = false
    /// After a fix that installed itself. Gone once clicked, or the next time Prune opens.
    var showsMark = false

    private var isWaitingToInstall = false
    private var reminder = UserDefaults.standard.data(forKey: "updateReminder").flatMap { try? JSONDecoder().decode(UpdateReminder.self, from: $0) } ?? UpdateReminder() {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(reminder), forKey: "updateReminder") }
    }

    /// Once, when Prune opens.
    func greet(isNewUser: Bool) {
        guard let version else { return }
        let news = VersionNews.after(last: UserDefaults.standard.string(forKey: "lastVersion"), now: version, isNewUser: isNewUser)
        UserDefaults.standard.set(version, forKey: "lastVersion")
        showsNews = news == .dialog
        showsMark = news == .mark
    }

    private var canLook: Bool {
        switch step {
        case .idle, .newest, .found: !isAsking
        default: false
        }
    }

    /// Makes the button appear, and asks when that is due. No word about a check that failed.
    func watch(_ app: AppState) async {
        while !Task.isCancelled {
            var hasFailed = false
            if checksDaily, let version, canLook {
                do {
                    if let update = try await AppUpdater.check(current: version), canLook {
                        step = .found(update)
                        var isFix = installsFixes && VersionNews.isFix(update.version, after: version)
                        // Only a release replaces itself unasked: someone's own build would lose their changes.
                        if isFix { isFix = await AppUpdater.isRelease(Bundle.main.bundleURL) }
                        if isFix, !isWaitingToInstall { Task { await installWhenAway(update, app) } }
                        if reminder.isDue(for: update.version, givesTime: isFix) {
                            while app.isOccupied { try await Task.sleep(for: .seconds(1)) }
                            if case .found = step { isAsking = true }
                        }
                    }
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

    /// Ends with Prune closing and opening again, but never in the middle of something.
    func install(_ app: AppState) async {
        guard case .found(let update) = step else { return }
        step = .installing(update)
        do throws(AppUpdater.Problem) {
            try await AppUpdater.install(update, over: Bundle.main.bundleURL) {
                while app.isBusy { try? await Task.sleep(for: .milliseconds(300)) }
            }
        } catch { step = .failed(error); return }
        await reopen(app)
    }

    /// The button stays, for whoever does not want to wait. A minute, so a quick look at another app does not count.
    private func installWhenAway(_ update: AppUpdate, _ app: AppState) async {
        isWaitingToInstall = true
        defer { isWaitingToInstall = false }
        do throws(AppUpdater.Problem) {
            try await AppUpdater.install(update, over: Bundle.main.bundleURL) {
                var seconds = 0
                while seconds < 60 {
                    try? await Task.sleep(for: .seconds(5))
                    seconds = app.isAway && installsFixes && !isBusy ? seconds + 5 : 0
                }
                step = .installing(update)
            }
        } catch {
            if step == .installing(update) { step = .found(update) }
            return
        }
        await reopen(app, inBackground: true)
    }

    private func reopen(_ state: AppState, inBackground: Bool = false) async {
        // Replacing the app took a few seconds, enough to start something new.
        while state.isBusy { try? await Task.sleep(for: .milliseconds(300)) }
        let app = Bundle.main.bundleURL
        let helper = Process()
        helper.executableURL = URL(fileURLWithPath: "/bin/sh")
        // Opening it while this one still runs would only bring this one to the front.
        helper.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open $3 \"$2\"",
                            "sh", String(ProcessInfo.processInfo.processIdentifier), app.path, inBackground ? "-g" : ""]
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
