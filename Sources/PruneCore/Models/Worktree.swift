import Foundation

public struct Worktree: Equatable, Sendable {
    public var path: String
    public var head: String
    public var branch: String?
    public var isMain: Bool
    public var isDetached: Bool { branch == nil }

    public init(path: String, head: String, branch: String?, isMain: Bool) {
        self.path = path
        self.head = head
        self.branch = branch
        self.isMain = isMain
    }
}
