public enum ActionOutcome: Equatable, Sendable {
    /// What was kept on purpose, or could not be moved, although the rest worked.
    public enum Note: Equatable, Sendable {
        case branchKept
        case foldersKept(Int)
        case leftoversKept(Int)
        /// The app closed, but this many of its helpers go on.
        case helpersRunning(Int)
        case homebrewUnfinished(command: String)
        /// macOS gets the room back a little later.
        case insideDocker
    }

    public enum Reason: Equatable, Sendable {
        case alreadyGone, changedSinceScan, inUseOrEmpty
        case alreadyClosed, offLimits, programRunning, stillOpen, stillRunning
        /// Another program started a part of the app, and that part ends with it.
        case usedBy(String)
        case gitRefused, notPermitted, notResponding
        case homebrewRefused(command: String)
        /// The user closed the password window.
        case cancelled
        case finderNotAllowed
        /// The same file it was a copy of is gone or changed.
        case twinGone
        case dockerClosed, dockerRefused
        /// Another program started the server again.
        case startedAgain
    }

    case done(freed: Int64, note: Note?)
    /// The situation changed since the scan, so nothing was touched.
    case skipped(Reason)
    case failed(Reason)
}
