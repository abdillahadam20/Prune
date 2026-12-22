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

private func ownAnswer(open: [String] = [], merged: [String] = []) -> String {
    """
    {"data":{"viewer":{"open":{"nodes":[\(open.joined(separator: ","))]},
     "merged":{"nodes":[\(merged.joined(separator: ","))]}}}}
    """
}

/// `nil` fields are written as JSON null, like GitHub leaves them.
private func ownNode(_ number: Int, updated: String = "2026-12-15T10:00:00Z", merged: String? = nil,
                     draft: Bool = false, review: String? = nil, mergeable: String? = nil,
                     checks: String? = nil, commits: String? = nil) -> String {
    let nodes = commits ?? #"[{"commit":{"statusCheckRollup":{"state":\#(checks.map { "\"\($0)\"" } ?? "null")}}}]"#
    return """
    {"number":\(number),"title":"Title \(number)","url":"https://github.com/a/b/pull/\(number)","isDraft":\(draft),
     "reviewDecision":\(review.map { "\"\($0)\"" } ?? "null"),"mergeable":\(mergeable.map { "\"\($0)\"" } ?? "null"),
     "updatedAt":"\(updated)","mergedAt":\(merged.map { "\"\($0)\"" } ?? "null"),"repository":{"name":"b"},
     "commits":{"nodes":\(nodes)}}
    """
}

private let now = ISO8601DateFormatter().date(from: "2026-12-15T12:00:00Z")!

@Test func stagesTheUsersOwnPullRequests() throws {
    let json = ownAnswer(open: [
        ownNode(1, draft: true, mergeable: "CONFLICTING", checks: "FAILURE"),
        ownNode(2, mergeable: "CONFLICTING", checks: "FAILURE"),
        ownNode(3, checks: "FAILURE"),
        ownNode(4, checks: "ERROR"),
        ownNode(5, review: "CHANGES_REQUESTED", checks: "SUCCESS"),
        ownNode(6, review: "APPROVED", commits: "[]"),
        ownNode(7, review: "APPROVED", checks: "SUCCESS"),
        ownNode(8, checks: "SUCCESS"),
        ownNode(9, review: "APPROVED", checks: "PENDING"),
    ])
    let found = try #require(PullRequestScanner.own(from: json, now: now))
    #expect(found.map(\.number) == [9, 8, 7, 6, 5, 4, 3, 2, 1])
    #expect(found.map(\.stage) == [.waiting, .waiting, .ready, .ready, .needsYou, .needsYou, .needsYou, .needsYou, .draft])
    #expect(found.map(\.trouble) == [.checksRunning, nil, nil, nil, .changesRequested, .failedChecks, .failedChecks, .conflict, nil])
    #expect(found.first?.title == "Title 9")
    #expect(found.first?.project == "b")
}

@Test func skipsPullRequestsGitHubWouldNotShow() throws {
    let json = ownAnswer(open: [ownNode(1), "null", ownNode(2)], merged: ["null", ownNode(3, merged: "2026-12-10T09:00:00Z")])
    let found = try #require(PullRequestScanner.own(from: json, now: now))
    #expect(found.map(\.number) == [2, 1, 3])
}

@Test func readsTheMissingPartsOfAnOwnPullRequest() throws {
    let json = ownAnswer(open: [ownNode(1, updated: "2026-12-01T10:00:00Z", commits: "[]")],
                         merged: [ownNode(2, merged: "2026-12-10T09:00:00Z")])
    let found = try #require(PullRequestScanner.own(from: json, now: now))
    #expect(found.map(\.number) == [2, 1])
    #expect(found.map(\.stage) == [.merged, .waiting])
    #expect(found.first?.date == ISO8601DateFormatter().date(from: "2026-12-10T09:00:00Z"))
}

@Test func keepsOnlyPullRequestsMergedInTheLastSevenDays() throws {
    let json = ownAnswer(merged: [ownNode(1, merged: "2026-12-09T12:00:00Z"),
                                  ownNode(2, merged: "2026-12-08T11:59:59Z")])
    #expect(try #require(PullRequestScanner.own(from: json, now: now)).map(\.number) == [1])
}

@Test func readsNothingFromAnAnswerGitHubWouldNotGive() {
    #expect(PullRequestScanner.own(from: "not json", now: now) == nil)
    #expect(PullRequestScanner.own(from: "{}", now: now) == nil)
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
