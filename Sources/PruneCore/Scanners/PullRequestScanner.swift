import Foundation

/// The only part of Prune that causes network traffic. It runs GitHub's own `gh` tool, and only after the user turned it on.
public enum PullRequestScanner {
    private static let fields = "number,url,state,isDraft,reviewDecision,statusCheckRollup,headRefOid,baseRefName,isCrossRepository"
    private static let environment = ["GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1", "DO_NOT_TRACK": "1", "NO_COLOR": "1"]

    /// Apps do not get the PATH of the user's shell.
    private static var executable: String? {
        ["/opt/homebrew/bin/gh", "/usr/local/bin/gh", "/opt/local/bin/gh"].first(where: FileManager.default.isExecutableFile)
    }

    public static func isOnGitHub(_ repo: URL) -> Bool {
        (try? Shell.git(["remote", "-v"], in: repo))?.contains("github") ?? false
    }

    public static func scan(_ items: [WorkItem]) async -> PullRequestScan {
        guard let gh = executable else { return PullRequestScan(problem: .notInstalled) }
        guard let accounts = accounts(gh) else { return PullRequestScan(problem: .notSignedIn) }
        let tasks = items.filter { !$0.worktree.isMain && $0.worktree.branch != nil && $0.state != .missing }
        let repos = Dictionary(grouping: tasks, by: \.repo)
        return await withTaskGroup(of: (String, [String: PullRequest]?)?.self) { group in
            for (repo, tasks) in repos {
                group.addTask(priority: .utility) {
                    guard isOnGitHub(repo) else { return nil }
                    return (repo.lastPathComponent, read(tasks, repo: repo, gh: gh, accounts: accounts))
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

    /// Nil when no account can read the project.
    private static func read(_ tasks: [WorkItem], repo: URL, gh: String, accounts: [Account]) -> [String: PullRequest]? {
        let bases = WorktreeInspector.baseRefs(ofRepo: repo).map { $0.hasPrefix("origin/") ? String($0.dropFirst(7)) : $0 }
        // People with a work and a private account: the one that can read the project is used for all its tasks.
        for account in accounts {
            var found: [String: PullRequest] = [:]
            var isReadable = true
            for task in tasks {
                guard let branch = task.worktree.branch else { continue }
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
    private static func run(_ gh: String, _ arguments: [String], in repo: URL, as account: Account) throws -> String {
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
}
