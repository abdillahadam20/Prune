import Foundation

/// Lets Finder move an app to the Trash when that takes the Mac's password. macOS asks for it in its own window, and
/// Prune never sees it. Finder also takes out an app's system extensions, which moving the app alone would leave behind.
public enum Finder {
    public enum Answer: Equatable, Sendable {
        case moved, cancelled
        /// macOS asks once whether Prune may use Finder, and the user said no.
        case notAllowed
        case failed
    }

    private static let script = ["on run argv", "with timeout of 900 seconds",
                                 "tell application \"Finder\" to delete (POSIX file (item 1 of argv) as alias)", "end timeout", "end run"]

    static func trash(_ app: URL) -> Answer {
        // The path goes along as an argument, never as part of the script.
        let result = try? Shell.execute("/usr/bin/osascript", script.flatMap { ["-e", $0] } + [app.path], timeout: 960)
        return answer(status: result?.status ?? 1, errors: result?.stderr ?? "")
    }

    static func answer(status: Int32, errors: String) -> Answer {
        if status == 0 { return .moved }
        if errors.contains("(-128)") { return .cancelled }
        return errors.contains("(-1743)") ? .notAllowed : .failed
    }
}
