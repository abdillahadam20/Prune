public enum ActionOutcome: Equatable, Sendable {
    /// `note` tells what was kept on purpose, if anything.
    case done(freed: Int64, note: String?)
    /// The situation changed since the scan, so nothing was touched.
    case skipped(String)
    case failed(String)
}
