import Foundation
import Testing
@testable import PruneCore

@Test func writesTheNoteAsTheFormExpectsIt() {
    var note = FeedbackNote()
    #expect(!note.isReady)
    note.kind = .idea
    note.text = "  a+b & c=d\né "
    #expect(note.isReady)
    #expect(FeedbackSender.body(note, version: "0.1.1") ==
        "entry.1925272755=An%20idea%20%2F%20Ide%20atau%20saran&entry.1291145846=a%2Bb%20%26%20c%3Dd%0A%C3%A9&entry.1269211061=Mac&entry.1534132355=0.1.1")
    note.email = "dina@example.com"
    note.stars = 4
    #expect(FeedbackSender.body(note, version: nil).hasSuffix("entry.1269211061=Mac&entry.9136434=dina%40example.com&entry.595691737=4"))
}

@Test func aClosedFormIsNotASentNote() {
    func answer(_ page: String, _ status: Int) -> URLResponse {
        HTTPURLResponse(url: URL(string: "https://docs.google.com/forms/d/e/x/\(page)")!, statusCode: status, httpVersion: nil, headerFields: nil)!
    }
    #expect(FeedbackSender.isAccepted(answer("formResponse", 200)))
    #expect(!FeedbackSender.isAccepted(answer("formResponse", 400)))
    #expect(!FeedbackSender.isAccepted(answer("closedform", 200)))
}
