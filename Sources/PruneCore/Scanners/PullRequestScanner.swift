import Foundation

/// The only part of Prune that causes network traffic. It runs GitHub's own `gh` tool, and only after the user turned it on.
public enum PullRequestScanner {
    private static let fields = "number,url,state,isDraft,reviewDecision,statusCheckRollup,headRefOid,baseRefName,isCrossRepository"
    private static let environment = ["GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "DO_NOT_TRACK": "1", "NO_COLOR": "1"]

    /// Apps do not get the PATH of the user's shell.
    private static var executable: String? {
        ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/opt/local/bin/gh"].first(where: FileManager.default.isExecutableFile)
    }

    /// Whether GitHub's own tool is where Prune looks for it.
    public static var isInstalled: Bool { executable != nil }

    public static func isOnGitHub(_ repo: URL) -> Bool {
        (try? Shell.git(["remote", "-v"], in: repo))?.contains("github") ?? false
    }

    public static func scan(_ items: [WorkItem]) async -> PullRequestScan {
        guard let gh = executable else { return PullRequestScan(problem: .notInstalled) }
        guard let accounts = accounts(gh) else { return PullRequestScan(problem: .notSignedIn) }
        let tasks = items.filter { (!$0.worktree.isMain || $0.ownBranch != nil) && $0.branchOnGitHub != nil && $0.state != .missing }
        let repos = Dictionary(grouping: tasks, by: \.repo)
        return await withTaskGroup(of: (String, [String: PullRequest]?)?.self) { group in
            for (repo, tasks) in repos {
                group.addTask(priority: .utility) {
                    guard isOnGitHub(repo) else { return nil }
                    let found = read(tasks, repo: repo, gh: gh, accounts: accounts)
                    // Without a task in it, nobody waits for this project's answer.
                    return found == nil && tasks.allSatisfy(\.worktree.isMain) ? nil : (repo.lastPathComponent, found)
                }
            }
            var scan = PullRequestScan()
            var unreadable: [String] = []
            for await case let (name, found)? in group {
                if let found { scan.found.merge(found) { first, _ in first } } else { unreadable.append(name) }
            }
            if !unreadable.isEmpty { scan.problem = .unreadable(unreadable.sorted()) }
            return scan
        }
    }

    private static let ownQuery = """
        query { viewer { open: pullRequests(states: OPEN, first: 50, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { ...F commits(last: 1) { nodes { commit { statusCheckRollup { state } } } } } } merged: pullRequests(states: MERGED, first: 100, orderBy: {field: UPDATED_AT, direction: DESC}) { nodes { ...F } } } } fragment F on PullRequest { number title url isDraft reviewDecision mergeable updatedAt mergedAt repository { name } }
        """

    /// The user's own pull requests in every project, newest first. Nil when no account could answer.
    public static func own(now: Date = Date()) async -> (found: [OwnPullRequest]?, problem: PullRequestScan.Problem?) {
        guard let gh = executable else { return (nil, .notInstalled) }
        guard let accounts = accounts(gh) else { return (nil, .notSignedIn) }
        let answers = await withTaskGroup(of: (String, [OwnPullRequest]?).self) { group in
            for account in accounts {
                group.addTask(priority: .utility) {
                    guard let json = try? run(gh, ["api", "graphql", "--hostname", account.host, "-f", "query=" + ownQuery], as: account)
                    else { return (account.login, nil) }
                    return (account.login, own(from: json, now: now))
                }
            }
            var answers: [(String, [OwnPullRequest]?)] = []
            for await answer in group { answers.append(answer) }
            return answers
        }
        // An account that could not answer is named, so half a list is never read as "nothing at all".
        let failed = answers.filter { $0.1 == nil }.map { $0.0 }.sorted()
        let read = answers.compactMap { $0.1 }
        // The same pull request may come back from two accounts.
        var merged: [URL: OwnPullRequest] = [:]
        for answer in read { for request in answer { merged[request.url] = request } }
        return (read.isEmpty ? nil : merged.values.sorted(by: newestFirst),
                failed.isEmpty ? nil : .unreadable(failed))
    }

    private static func newestFirst(_ one: OwnPullRequest, _ other: OwnPullRequest) -> Bool {
        one.date == other.date ? one.url.absoluteString > other.url.absoluteString : one.date > other.date
    }

    /// Nil when no account can read the project.
    private static func read(_ tasks: [WorkItem], repo: URL, gh: String, accounts: [Account]) -> [String: PullRequest]? {
        let bases = WorktreeInspector.baseRefs(ofRepo: repo).map { $0.hasPrefix("origin/") ? String($0.dropFirst(7)) : $0 }
        // People with a work and a private account: the one that can read the project is used for all its tasks.
        for account in accounts {
            var found: [String: PullRequest] = [:]
            var isReadable = true
            for task in tasks {
                guard let branch = task.branchOnGitHub else { continue }
                let arguments = ["pr", "list", "--head", branch, "--state", "all", "--limit", "10", "--json", fields]
                guard let json = try? run(gh, arguments, in: repo, as: account) else { isReadable = false; break }
                found[task.worktree.path] = pick(from: json, head: task.worktree.head, bases: bases)
            }
            if isReadable { return found }
        }
        return nil
    }

    // MARK: Accounts

    struct Account: Decodable {
        var login: String
        var host: String
        var active: Bool
        var state: String
    }

    private static func accounts(_ gh: String) -> [Account]? {
        struct Status: Decodable { var hosts: [String: [Account]] }
        guard let json = try? Shell.run(gh, ["auth", "status", "--json", "hosts"], environment: environment),
              let status = try? JSONDecoder().decode(Status.self, from: Data(json.utf8)) else { return nil }
        let working = status.hosts.values.joined().filter { $0.state == "success" }
        return working.isEmpty ? nil : working.sorted { $0.active && !$1.active }
    }

    /// `gh` keeps the token. For an account that is not the active one, it is handed straight back to `gh` and never stored.
    private static func run(_ gh: String, _ arguments: [String], in repo: URL? = nil, as account: Account) throws -> String {
        var environment = environment
        if !account.active {
            let token = try Shell.run(gh, ["auth", "token", "--hostname", account.host, "--user", account.login], environment: environment)
            environment[account.host == "github.com" ? "GH_TOKEN" : "GH_ENTERPRISE_TOKEN"] = token.trimmed
        }
        return try Shell.run(gh, arguments, in: repo, environment: environment, timeout: 20)
    }

    // MARK: Reading the answer

    private struct Answer: Decodable {
        struct Check: Decodable { var conclusion: String?; var state: String? }
        var number: Int
        var url: URL
        var state: String
        var isDraft: Bool
        var reviewDecision: String?
        var statusCheckRollup: [Check]?
        var headRefOid: String
        var baseRefName: String
        var isCrossRepository: Bool
    }

    /// The pull request for exactly this commit, or else the newest one, open ones first.
    static func pick(from json: String, head: String, bases: [String]) -> PullRequest? {
        guard let answers = try? JSONDecoder().decode([Answer].self, from: Data(json.utf8)) else { return nil }
        // Someone else's fork may use the same branch name.
        let own = answers.filter { !$0.isCrossRepository || $0.headRefOid == head }
        let newest = own.sorted { $0.number > $1.number }
        guard let answer = newest.first(where: { $0.state == "OPEN" }) ?? newest.first(where: { $0.headRefOid == head }) ?? newest.first
        else { return nil }
        let failures: Set<String> = ["FAILURE", "ERROR", "TIMED_OUT", "STARTUP_FAILURE"]
        let state: PullRequest.State = switch answer.state {
        case "MERGED": .merged
        case "CLOSED": .closed
        default: answer.isDraft ? .draft : .open
        }
        return PullRequest(number: answer.number, url: answer.url, state: state,
                           isApproved: answer.reviewDecision == "APPROVED",
                           changesRequested: answer.reviewDecision == "CHANGES_REQUESTED",
                           hasFailedChecks: answer.statusCheckRollup?.contains { failures.contains($0.conclusion ?? $0.state ?? "") } ?? false,
                           head: answer.headRefOid, base: answer.baseRefName,
                           isInMain: state == .merged && bases.contains(answer.baseRefName))
    }

    // MARK: The user's own pull requests

    private struct OwnAnswer: Decodable {
        struct Request: Decodable {
            struct Repository: Decodable { var name: String }
            struct Rollup: Decodable { var state: String? }
            struct Commit: Decodable { var statusCheckRollup: Rollup? }
            struct CommitNode: Decodable { var commit: Commit }
            struct Commits: Decodable { var nodes: [CommitNode] }

            var number: Int
            var title: String
            var url: URL
            var isDraft: Bool
            var reviewDecision: String?
            var mergeable: String?
            var updatedAt: String
            var mergedAt: String?
            var repository: Repository
            /// Asked for open ones only, because reading checks is slow.
            var commits: Commits?
        }

        // A project behind a company sign-in comes back as null: the rest of the list still counts.
        struct Nodes: Decodable { var nodes: [Request?] }
        struct Viewer: Decodable { var open: Nodes; var merged: Nodes }
        struct Data: Decodable { var viewer: Viewer }

        var data: Data
    }

    /// The pull requests in GitHub's answer, newest first. Nil when it is not that answer.
    static func own(from json: String, now: Date) -> [OwnPullRequest]? {
        guard let answer = try? JSONDecoder().decode(OwnAnswer.self, from: Data(json.utf8)) else { return nil }
        let oldest = now.addingTimeInterval(-7 * 24 * 60 * 60)
        var found: [OwnPullRequest] = []
        for request in answer.data.viewer.open.nodes.compactMap({ $0 }) {
            guard let date = isoDate(request.updatedAt) else { continue }
            let (stage, trouble) = stage(of: request)
            found.append(OwnPullRequest(number: request.number, title: request.title, project: request.repository.name,
                                        url: request.url, date: date, stage: stage, trouble: trouble))
        }
        for request in answer.data.viewer.merged.nodes.compactMap({ $0 }) {
            guard let stamp = request.mergedAt, let date = isoDate(stamp), date >= oldest else { continue }
            found.append(OwnPullRequest(number: request.number, title: request.title, project: request.repository.name,
                                        url: request.url, date: date, stage: .merged, trouble: nil))
        }
        return found.sorted(by: newestFirst)
    }

    /// Stage for an open one, first match wins.
    private static func stage(of request: OwnAnswer.Request) -> (OwnPullRequest.Stage, OwnPullRequest.Trouble?) {
        let checks = request.commits?.nodes.last?.commit.statusCheckRollup?.state
        if request.isDraft { return (.draft, nil) }
        if request.mergeable == "CONFLICTING" { return (.needsYou, .conflict) }
        if checks == "FAILURE" || checks == "ERROR" { return (.needsYou, .failedChecks) }
        if request.reviewDecision == "CHANGES_REQUESTED" { return (.needsYou, .changesRequested) }
        if request.reviewDecision == "APPROVED", checks == nil || checks == "SUCCESS" { return (.ready, nil) }
        if request.reviewDecision == "APPROVED" { return (.waiting, .checksRunning) }
        return (.waiting, nil)
    }

    private static func isoDate(_ text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        if let date = plain.date(from: text) { return date }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text)
    }
}
