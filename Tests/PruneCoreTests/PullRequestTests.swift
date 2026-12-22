import Foundation
import Testing
@testable import PruneCore

private func answer(_ number: Int, _ state: String, head: String, base: String = "main", fork: Bool = false,
                    review: String = "", checks: String = "") -> String {
    """
    {"number":\(number),"url":"https://github.com/a/b/pull/\(number)","state":"\(state)","isDraft":false,"reviewDecision":"\(review)",
     "statusCheckRollup":[\(checks)],"headRefOid":"\(head)","baseRefName":"\(base)","isCrossRepository":\(fork)}
    """
}

@Test func picksThePullRequestOfThisTask() {
    let read = { (json: [String]) in PullRequestScanner.pick(from: "[" + json.joined(separator: ",") + "]", head: "aaa", bases: ["main"]) }

    #expect(read([]) == nil)
    #expect(read([answer(1, "MERGED", head: "aaa")])?.isInMain == true)
    #expect(read([answer(1, "MERGED", head: "aaa", base: "other-task")])?.isInMain == false)
    #expect(read([answer(1, "MERGED", head: "aaa"), answer(2, "OPEN", head: "bbb")])?.number == 2)
    #expect(read([answer(3, "OPEN", head: "bbb", fork: true)]) == nil)
    let failing = read([answer(4, "OPEN", head: "aaa", review: "APPROVED", checks: #"{"conclusion":"SUCCESS"},{"state":"FAILURE"}"#)])
    #expect(failing?.isApproved == true && failing?.hasFailedChecks == true)
    #expect(PullRequestScanner.pick(from: "not json", head: "aaa", bases: ["main"]) == nil)
}

/// A squash merge leaves no trace in git: only GitHub knows the work is in main.
@Test func removesASquashMergedTaskButKeepsItsBranch() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("shop"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "shop")
    try box.commit("a.txt", in: "shop")
    try box.git(["worktree", "add", "-q", "-b", "fix/total", "../shop-fix"], in: "shop")
    try box.commit("b.txt", in: "shop-fix")
    var task = try #require(WorkScanner.inspect(repo: box.folder("shop")).first { !$0.worktree.isMain })
    #expect(task.category() == .active)

    var pull = PullRequest(number: 7, url: URL(string: "https://github.com/a/b/pull/7")!, state: .merged, isApproved: true,
                           changesRequested: false, hasFailedChecks: false, head: task.worktree.head, base: "main", isInMain: true)
    task.pullRequest = pull
    #expect(task.category() == .done)

    // One more commit after the merge exists only here.
    pull.head = "0000"
    var newer = task
    newer.pullRequest = pull
    #expect(newer.category() == .active)
    #expect(Cleaner.removeWorktree(newer) == .skipped(.changedSinceScan))

    // A new file since the scan.
    try box.write("shop-fix/draft.txt")
    #expect(Cleaner.removeWorktree(task) == .skipped(.changedSinceScan))
    try FileManager.default.removeItem(at: box.folder("shop-fix/draft.txt"))

    guard case .done(_, let note) = Cleaner.removeWorktree(task) else { Issue.record("not removed"); return }
    #expect(note == .branchKept)
    #expect(!FileManager.default.fileExists(atPath: box.folder("shop-fix").path))
    #expect(Shell.gitSucceeds(["rev-parse", "--verify", "--quiet", "fix/total"], in: box.folder("shop")))
}
