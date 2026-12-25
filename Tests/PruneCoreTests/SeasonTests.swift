import Foundation
import Testing
@testable import PruneCore

@Test func dressesUpOnlyAroundTheHolidays() throws {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = try #require(TimeZone(identifier: "Asia/Jakarta"))
    func season(_ year: Int, _ month: Int, _ day: Int) throws -> Season? {
        Season.on(try #require(calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))), calendar: calendar)
    }
    #expect(try season(2026, 12, 14) == nil)
    #expect(try season(2026, 12, 15) == .christmas)
    #expect(try season(2026, 12, 26) == .christmas)
    #expect(try season(2026, 12, 27) == .newYear)
    #expect(try season(2027, 1, 5) == .newYear)
    #expect(try season(2027, 1, 6) == nil)
    #expect(try season(2027, 7, 1) == nil)
}
