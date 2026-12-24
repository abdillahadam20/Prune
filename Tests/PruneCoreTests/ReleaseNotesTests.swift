import Foundation
import Testing
@testable import PruneCore

@Test func listsTheNewestVersionFirst() {
    let versions = ReleaseNotes.all.map(\.version)
    #expect(versions == versions.sorted { $0.compare($1, options: .numeric) == .orderedDescending })
    #expect(Set(versions).count == versions.count && versions.last == "0.1.0")
    #expect(ReleaseNotes.all.allSatisfy { !$0.lines.isEmpty })
}
