import Foundation

/// What to say after Prune was updated, and when to ask about an update that waits.
public enum VersionNews: Equatable, Sendable {
    /// Nothing changed, or Prune is new here.
    case none
    /// Only fixes: a small mark is enough.
    case mark
    /// Something new to tell.
    case dialog

    /// `last` is the version that ran before this one. Versions up to 0.4.1 did not write it down.
    public static func after(last: String?, now: String, isNewUser: Bool) -> VersionNews {
        if isNewUser { return .none }
        guard let last else { return .dialog }
        guard now.compare(last, options: .numeric) == .orderedDescending else { return .none }
        return isFix(now, after: last) ? .mark : .dialog
    }

    /// 0.4.2 after 0.4.1, but not 0.5.0: only the last number went up.
    public static func isFix(_ new: String, after old: String) -> Bool {
        let new = new.split(separator: "."), old = old.split(separator: ".")
        return new.count == 3 && old.count == 3 && new.prefix(2) == old.prefix(2)
    }
}

/// Keeps the question about an update from coming back every day.
public struct UpdateReminder: Codable, Equatable, Sendable {
    private var version = ""
    private var date = Date.distantPast

    public init() {}

    /// True once for a new version, and then once a week. With `givesTime` the first week passes in silence.
    public mutating func isDue(for version: String, givesTime: Bool = false, now: Date = Date()) -> Bool {
        let isNew = version != self.version
        guard isNew || now.timeIntervalSince(date) >= 7 * 24 * 60 * 60 else { return false }
        self.version = version
        date = now
        return !(isNew && givesTime)
    }
}
