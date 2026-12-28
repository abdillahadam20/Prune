/// Something git ignores that exists only in one task's folder, and what it most likely is.
public struct LocalFile: Equatable, Sendable {
    public enum Kind: Sendable {
        /// A build or a start of the project makes it again.
        case rebuilt
        /// Such as .env, which often holds passwords.
        case settings
        case key, database
        /// Settings of an editor or an AI tool.
        case tool
        case unknown
    }

    public var path: String
    public var kind: Kind
}
