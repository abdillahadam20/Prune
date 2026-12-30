import Foundation
import Testing
@testable import PruneCore

/// A throwaway repo in a temp folder, driven with the real git.
struct Sandbox {
    let root: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("prune-test-\(UUID().uuidString)")
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func folder(_ path: String) -> URL { root.appendingPathComponent(path) }

    @discardableResult
    func git(_ args: [String], in path: String) throws -> String {
        let identity = ["-c", "user.name=Test", "-c", "user.email=test@example.com",
                        "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
                        // Its upkeep in the background would count as a program using the folder.
                        "-c", "maintenance.auto=false", "-c", "gc.auto=0"]
        // The person at the keyboard, so without the limits the app sets itself.
        return try Shell.run("/usr/bin/git", identity + args, in: folder(path), environment: ["GIT_TERMINAL_PROMPT": "0"])
    }

    func write(_ path: String, _ text: String = "x") throws {
        let url = folder(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func commit(_ file: String, in path: String) throws {
        try write("\(path)/\(file)", UUID().uuidString)
        try git(["add", "."], in: path)
        try git(["commit", "-q", "-m", file], in: path)
    }

    func remove() { try? FileManager.default.removeItem(at: root) }
}

@Test func findsReposAndSkipsDependencyFolders() throws {
    let box = try Sandbox()
    defer { box.remove() }
    for path in ["work/app/.git", "work/deep/a/b/lib/.git", "work/app2/node_modules/pkg/.git", "Library/thing/.git"] {
        try FileManager.default.createDirectory(at: box.folder(path), withIntermediateDirectories: true)
    }
    try box.write("work/linked/.git", "gitdir: /elsewhere")

    // macOS names the temp folder both /var and /private/var, so compare the part after the sandbox.
    let found = RepoFinder.repos(under: box.root).map { $0.path.components(separatedBy: box.root.lastPathComponent + "/").last ?? "" }

    #expect(found == ["work/app", "work/deep/a/b/lib"])
}

@Test func tellsMergedFreshAndUnfinishedWorkApart() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.commit("readme", in: "app")

    try box.git(["worktree", "add", "-q", "-b", "feat/done", "../done"], in: "app")
    try box.commit("feature", in: "done")
    try box.git(["merge", "-q", "--no-ff", "-m", "merge", "feat/done"], in: "app")

    try box.git(["worktree", "add", "-q", "-b", "feat/fresh", "../fresh"], in: "app")

    // Branched before main moved on, then only fast-forwarded to main: still nothing of its own.
    try box.git(["worktree", "add", "-q", "-b", "feat/synced", "../synced", "main~1"], in: "app")
    try box.git(["merge", "-q", "--ff-only", "main"], in: "synced")

    try box.git(["worktree", "add", "-q", "-b", "feat/wip", "../wip"], in: "app")
    try box.commit("wip", in: "wip")
    try box.write("wip/unsaved.txt")

    try box.git(["worktree", "add", "-q", "-b", "feat/gone", "../gone"], in: "app")
    try FileManager.default.removeItem(at: box.folder("gone"))

    let items = WorkScanner.inspect(repo: box.folder("app"))
    let byBranch = Dictionary(uniqueKeysWithValues: items.map { ($0.worktree.branch ?? "", $0) })

    #expect(byBranch["main"]?.state == .main)
    #expect(byBranch["feat/done"]?.state == .merged(into: "main"))
    #expect(byBranch["feat/done"]?.category() == .done)
    #expect(byBranch["feat/fresh"]?.state == .noCommits)
    #expect(byBranch["feat/fresh"]?.category() == .active)
    #expect(byBranch["feat/synced"]?.state == .noCommits)
    #expect(byBranch["feat/wip"]?.state == .unmerged(ahead: 1))
    #expect(byBranch["feat/wip"]?.uncommittedFiles == 1)
    #expect(byBranch["feat/gone"]?.state == .missing)
}

@Test func groupsByStateAndAge() {
    let now = Date(timeIntervalSince1970: 100 * 24 * 3600)
    let old = now.addingTimeInterval(-40 * 24 * 3600)
    func item(_ state: WorkState, unsaved: Int? = 0, last: Date? = nil) -> WorkItem {
        WorkItem(repo: URL(fileURLWithPath: "/r"), worktree: Worktree(path: "/r/w", head: "", branch: "b", isMain: false),
                 state: state, uncommittedFiles: unsaved, lastCommit: last ?? now)
    }

    #expect(item(.merged(into: "main")).category(now: now) == .done)
    #expect(item(.merged(into: "main"), unsaved: 2).category(now: now) == .needsCheck)
    #expect(item(.merged(into: "main"), unsaved: nil).category(now: now) == .needsCheck)
    #expect(item(.unmerged(ahead: 3), unsaved: 5).category(now: now) == .active)
    #expect(item(.unmerged(ahead: 3), last: old).category(now: now) == .needsCheck)
    #expect(item(.missing).category(now: now) == .done)
    #expect(item(.main, last: old).category(now: now) == .active)
}

@Test func tellsAnEmptyTaskFromANewOne() {
    let now = Date(timeIntervalSince1970: 100 * 24 * 3600)
    func item(_ state: WorkState = .noCommits, unsaved: Int? = 0, days: Double?, onlyMain: Bool = false) -> WorkCategory {
        WorkItem(repo: URL(fileURLWithPath: "/r"), worktree: Worktree(path: "/r/w", head: "", branch: "b", isMain: false), state: state, uncommittedFiles: unsaved,
                 lastCommit: now, createdAt: days.map { now.addingTimeInterval(-$0 * 24 * 3600) }, hasOnlyMainFiles: onlyMain).category(now: now)
    }
    #expect(item(days: 1) == .active && item(days: 6) == .needsCheck && item(days: nil) == .active)
    #expect(item(unsaved: 2, days: 6) == .active && item(unsaved: nil, days: 6) == .active)
    #expect(item(.unmerged(ahead: 1), days: 6) == .active)
    // Never "done": only the user ticks these.
    #expect(item(unsaved: 2, days: 6, onlyMain: true) == .needsCheck)
}

@Test func knowsWhenMainAlreadyHasTheChanges() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.write("app/page.txt", "one")
    try box.git(["add", "."], in: "app")
    try box.git(["commit", "-q", "-m", "one"], in: "app")
    try box.git(["worktree", "add", "-q", "-b", "feat/same", "../same"], in: "app")
    // The same work came into main another way, and main went on after that.
    for text in ["two", "three"] {
        try box.write("app/page.txt", text)
        try box.write("app/new [1].txt", text)
        try box.git(["add", "."], in: "app")
        try box.git(["commit", "-q", "-m", text], in: "app")
    }
    func item() throws -> WorkItem { try #require(WorkScanner.inspect(repo: box.folder("app"), processes: []).first { !$0.worktree.isMain }) }
    #expect(try !item().hasOnlyMainFiles)
    try box.write("same/page.txt", "two")
    try box.write("same/new [1].txt", "two")
    #expect(try item().hasOnlyMainFiles && item().uncommittedFiles == 2 && item().category() == .needsCheck)
    // One of them exists only here, or sits under another name.
    try box.write("same/new [1].txt", "mine")
    #expect(try !item().hasOnlyMainFiles)
    try FileManager.default.removeItem(at: box.folder("same/new [1].txt"))
    try box.write("same/other.txt", "two")
    #expect(try !item().hasOnlyMainFiles)
    try FileManager.default.removeItem(at: box.folder("same/other.txt"))
    #expect(try item().hasOnlyMainFiles)
    try FileManager.default.removeItem(at: box.folder("same/page.txt"))
    try FileManager.default.createSymbolicLink(at: box.folder("same/page.txt"), withDestinationURL: box.folder("app/page.txt"))
    #expect(try !item().hasOnlyMainFiles)
}

@Test func readsPrunableFlag() {
    let porcelain = """
    worktree /a
    HEAD 1111111111111111111111111111111111111111
    branch refs/heads/main

    worktree /b
    HEAD 2222222222222222222222222222222222222222
    branch refs/heads/x
    prunable gitdir file points to non-existent location

    """
    #expect(WorktreeScanner.parse(porcelain: porcelain).map(\.isPrunable) == [false, true])
}

@Test func tellsWhoElseHoldsWorkWithoutABranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.commit("readme", in: "app")
    try box.git(["worktree", "add", "-q", "--detach", "../look"], in: "app")
    try box.git(["worktree", "add", "-q", "-b", "fix/total", "../fix"], in: "app")
    try box.commit("one", in: "fix")
    try box.git(["worktree", "add", "-q", "--detach", "../older", "fix/total"], in: "app")
    try box.commit("two", in: "fix")
    try box.git(["branch", "a-later-one", "fix/total"], in: "app")
    try box.git(["worktree", "add", "-q", "--detach", "../qa", "fix/total"], in: "app")
    try box.git(["branch", "-D", "a-later-one"], in: "app")
    try box.git(["worktree", "add", "-q", "--detach", "../alone"], in: "app")
    try box.commit("three", in: "alone")

    let items = Dictionary(uniqueKeysWithValues: WorkScanner.inspect(repo: box.folder("app"), processes: [])
        .map { (URL(fileURLWithPath: $0.worktree.path).lastPathComponent, $0) })
    #expect(items["look"]?.holder == .main("main") && items["look"]?.category() == .needsCheck)
    #expect(items["qa"]?.holder == .branch("fix/total") && items["qa"]?.category() == .active)
    #expect(items["older"]?.holder == .branch("fix/total"))
    #expect(items["alone"]?.state == .detached && items["alone"]?.holder == nil && items["alone"]?.category() == .active)
    #expect(items["fix"]?.holder == nil && items["fix"]?.branchOnGitHub == "fix/total")

    // GitHub merged the branch: the copy that was only for testing it is no longer in progress, and never ticked by Prune.
    var copy = try #require(items["qa"])
    #expect(copy.branchOnGitHub == "fix/total")
    copy.pullRequest = PullRequest(number: 84, url: URL(string: "https://github.com/a/b/pull/84")!, state: .merged, isApproved: true,
                                   changesRequested: false, hasFailedChecks: false, head: copy.worktree.head, base: "main", isInMain: true)
    #expect(copy.isDetachedInMain && !copy.isMerged && copy.category() == .needsCheck)
    copy.pullRequest?.head = "0000"
    #expect(!copy.isDetachedInMain && copy.category() == .active)
}

@Test func tellsAProjectThatStayedOnAMergedBranch() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.commit("readme", in: "app")
    let project = { try #require(WorkScanner.inspect(repo: box.folder("app"), processes: []).first) }
    #expect(try project().ownBranch == nil && project().branchToReturnTo == nil)

    try box.git(["switch", "-q", "-c", "feat/size"], in: "app")
    #expect(try project().branchToReturnTo == nil)
    try box.commit("size", in: "app")
    var item = try project()
    #expect(item.ownBranch == .unmerged(ahead: 1) && item.branchToReturnTo == nil)
    // GitHub merged it, and git here does not know yet.
    item.pullRequest = PullRequest(number: 7, url: URL(string: "https://github.com/a/b/pull/7")!, state: .merged, isApproved: true,
                                   changesRequested: false, hasFailedChecks: false, head: item.worktree.head, base: "main", isInMain: true)
    #expect(item.branchToReturnTo == "main" && !item.canBeRemoved && item.category() == .active)
    item.pullRequest?.head = "0000"
    #expect(item.branchToReturnTo == nil)

    try box.git(["branch", "-f", "main", "feat/size"], in: "app")
    #expect(try project().branchToReturnTo == "main")
    // Merged often, never finished.
    try box.git(["branch", "-m", "develop"], in: "app")
    #expect(try project().branchToReturnTo == nil)
}
