import Foundation
import os

public enum Language: String, CaseIterable, Sendable {
    case english = "en", indonesian = "id"

    private static let stored = OSAllocatedUnfairLock(initialState: preferred)

    /// The language every text is written in from now on.
    public static var current: Language {
        get { stored.withLock { $0 } }
        set { stored.withLock { $0 = newValue } }
    }

    /// Follows macOS until the user picks one.
    static var preferred: Language {
        Locale.preferredLanguages.first?.hasPrefix("id") == true ? .indonesian : .english
    }

    public var locale: Locale { Locale(identifier: self == .indonesian ? "id_ID" : "en_US") }
}

/// Both languages side by side, so a text can never be missing in one of them.
public func tr(_ english: String, _ indonesian: String) -> String {
    Language.current == .indonesian ? indonesian : english
}

/// "1 task", "3 tasks", "3 pekerjaan".
public func counted(_ count: Int, _ english: String, _ indonesian: String) -> String {
    "\(count) " + tr(count == 1 ? english : english + "s", indonesian)
}

/// "3 days ago", "3 hari lalu".
public func ago(_ date: Date, now: Date = Date()) -> String {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = Language.current.locale
    return formatter.localizedString(for: date, relativeTo: now).replacingOccurrences(of: " yang lalu", with: " lalu")
}
