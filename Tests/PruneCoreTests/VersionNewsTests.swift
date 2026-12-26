import Foundation
import Testing
@testable import PruneCore

@Test func tellsAboutANewVersionOnceAndNeverToNewUsers() {
    #expect(VersionNews.after(last: nil, now: "0.5.0", isNewUser: true) == .none)
    #expect(VersionNews.after(last: nil, now: "0.5.0", isNewUser: false) == .dialog)
    #expect(VersionNews.after(last: "0.5.0", now: "0.5.0", isNewUser: false) == .none)
    #expect(VersionNews.after(last: "0.5.0", now: "0.5.1", isNewUser: false) == .mark)
    #expect(VersionNews.after(last: "0.5.9", now: "0.10.0", isNewUser: false) == .dialog)
    #expect(VersionNews.after(last: "0.6.0", now: "0.5.0", isNewUser: false) == .none)
}

@Test func onlyTheLastNumberMakesAFix() {
    #expect(VersionNews.isFix("0.4.2", after: "0.4.1"))
    #expect(!VersionNews.isFix("0.5.0", after: "0.4.1"))
    #expect(!VersionNews.isFix("1.4.1", after: "0.4.1"))
    #expect(!VersionNews.isFix("0.4.1.1", after: "0.4.1"))
}

@Test func asksAboutAnUpdateOnceAWeek() {
    let start = Date(timeIntervalSince1970: 0), day = 24.0 * 60 * 60
    // Outside #expect, which cannot call what changes the reminder.
    var reminder = UpdateReminder()
    let answers = [("0.5.0", 0.0), ("0.5.0", 6), ("0.5.0", 7), ("0.6.0", 8)].map { reminder.isDue(for: $0.0, now: start + $0.1 * day) }
    #expect(answers == [true, false, true, true])

    // A fix installs itself, so the question only comes when that did not happen for a week.
    var fix = UpdateReminder()
    let fixAnswers = [0.0, 6, 7].map { fix.isDue(for: "0.5.1", givesTime: true, now: start + $0 * day) }
    #expect(fixAnswers == [false, false, true])
}
