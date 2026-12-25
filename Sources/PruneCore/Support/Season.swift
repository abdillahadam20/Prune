import Foundation

/// The days on which Prune dresses up a little.
public enum Season: Equatable, Sendable {
    case christmas, newYear

    public static func on(_ date: Date, calendar: Calendar = Calendar(identifier: .gregorian)) -> Season? {
        let day = calendar.dateComponents([.month, .day], from: date)
        return switch (day.month ?? 0, day.day ?? 0) {
        case (12, 15...26): .christmas
        case (12, 27...31), (1, 1...5): .newYear
        default: nil
        }
    }
}
