import Foundation

/// Something an app or tool put in one of the folders macOS starts programs from.
public struct StartupItem: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable {
        /// Starts for this user.
        case own
        /// Starts for everyone who logs in to this Mac.
        case everyone
        /// Starts with the Mac, before anyone logs in, and with all rights.
        case system
    }

    /// The file that tells macOS to start it.
    public var file: URL
    public var label: String
    public var name: String
    public var kind: Kind
    /// The program with its arguments, as macOS runs it.
    public var command: String
    /// Nil when the file names no program.
    public var program: URL?
    /// The app the program is a part of.
    public var app: URL?
    /// Who signed the program. Nil when nobody did or it cannot be read.
    public var maker: String?
    /// False when it only runs when something asks for it, or on a schedule.
    public var startsRightAway: Bool
    /// Whether macOS has it switched on now. Nil when macOS does not say.
    public var isOn: Bool?
    /// The program is no longer there.
    public var isOrphan: Bool

    public var id: String { file.path }

    /// Only the name and the maker leave the Mac, and only when the user clicks.
    public var search: URL {
        var parts = URLComponents(string: "https://www.google.com/search")!
        // A plus sign would arrive as a space.
        parts.percentEncodedQuery = "q=" + ([name] + (maker.map { [$0] } ?? [])).joined(separator: " ")
            .addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
        return parts.url!
    }
}
