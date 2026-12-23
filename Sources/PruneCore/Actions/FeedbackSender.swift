import Foundation

public struct FeedbackNote: Equatable, Sendable {
    /// The answers as the form knows them. They must match the form word for word.
    public enum Kind: String, CaseIterable, Sendable {
        case broken = "Something is broken / Ada yang rusak"
        case idea = "An idea / Ide atau saran"
        case other = "Something else / Lainnya"
    }

    public var kind: Kind?
    public var text = ""
    public var email = ""
    /// One to five, or nil when the user gave none.
    public var stars: Int?

    public init() {}

    public var isReady: Bool { kind != nil && !text.trimmed.isEmpty }
}

/// Hands one note to the Google Form behind getprune.web.id/feedback. Goes online only when called, and only after a click on Send.
public enum FeedbackSender {
    public enum Problem: Error, Equatable, Sendable { case offline, refused }

    private static let form = URL(string: "https://docs.google.com/forms/d/e/1FAIpQLSeiCjphQ3PvhQBpupQNojXpanr-UsBQFsMjjErON3kW-cLNGA/formResponse")!

    public static func send(_ note: FeedbackNote, version: String?) async throws(Problem) {
        var request = URLRequest(url: form, timeoutInterval: 20)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(body(note, version: version).utf8)
        // Leaves no cookie of Google behind.
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let answer: URLResponse
        do { answer = try await session.data(for: request).1 } catch { throw .offline }
        guard isAccepted(answer) else { throw .refused }
    }

    /// A form that is closed answers 200 as well, but from another page.
    static func isAccepted(_ answer: URLResponse) -> Bool {
        (answer as? HTTPURLResponse)?.statusCode == 200 && answer.url?.lastPathComponent == "formResponse"
    }

    static func body(_ note: FeedbackNote, version: String?) -> String {
        [("1925272755", note.kind?.rawValue ?? ""), ("1291145846", note.text.trimmed), ("1269211061", "Mac"),
         ("1534132355", version ?? ""), ("9136434", note.email.trimmed),
         ("595691737", note.stars.map(String.init) ?? "")]
            .filter { !$0.1.isEmpty }
            .map { "entry.\($0.0)=\($0.1.addingPercentEncoding(withAllowedCharacters: plain) ?? "")" }
            .joined(separator: "&")
    }

    private static let plain = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
}
