import Foundation

public enum GitOutcome: Equatable, Sendable {
    case done
    /// The branch or its commits are no longer the ones the user saw, so nothing was touched.
    case changedMeanwhile
    /// The server has commits this folder lacks.
    case serverIsAhead
    /// Both sides have commits of their own. Joining them is a decision for the user's git app.
    case diverged
    /// The folder is on no branch and has commits no branch or tag holds, so switching would hide them.
    case wouldLoseCommits
    /// The server asked for a sign-in the user has not given yet.
    case notSignedIn(SignIn)
    /// The server could not be reached at all.
    case offline
    /// Git's own words, or those of a hook.
    case failed(String)
}

/// Commits, pushes and fetches for the Git screen, each only on a click. Nothing here forces, rewrites or discards.
public enum GitWriter {
    /// Records exactly the given files as they are on disk. What the user staged elsewhere stays staged.
    public static func commit(_ files: [WorkDetails.ChangedFile], summary: String, body: String, in copy: WorkingCopy) -> GitOutcome {
        guard let now = WorkingCopyScanner.read(copy.folder), now.branch != nil, now.branch == copy.branch, now.head == copy.head,
              !now.isUnfinished else { return .changedMeanwhile }
        let list = FileManager.default.temporaryDirectory.appendingPathComponent("prune-files-\(UUID().uuidString)")
        let newList = list.appendingPathExtension("new")
        defer { for file in [list, newList] { try? FileManager.default.removeItem(at: file) } }
        let known = Set((try? Shell.git(["ls-files", "-z"], in: copy.folder))?.split(separator: "\0").map(String.init) ?? [])
        // Also files whose removal is staged: git no longer lists them, but the last commit has them.
        let new = files.filter { $0.kind == .added && !known.contains($0.path) }
        do {
            try Data(files.map(\.path).joined(separator: "\0").utf8).write(to: list)
            try Data(new.map(\.path).joined(separator: "\0").utf8).write(to: newList)
        } catch {
            return .failed(error.localizedDescription)
        }
        let from = { (file: URL) in ["--pathspec-from-file=\(file.path)", "--pathspec-file-nul"] }
        // Git commits only files it has heard of.
        if !new.isEmpty, case .failed(let words) = run(["add", "--intent-to-add"] + from(newList), in: copy.folder) { return .failed(words) }
        let message = ["-m", summary] + (body.trimmed.isEmpty ? [] : ["-m", body])
        let outcome = run(["commit", "--only"] + message + from(list), in: copy.folder)
        // As it was before, when a hook said no.
        if outcome != .done, !new.isEmpty { _ = run(["reset", "--quiet"] + from(newList), in: copy.folder) }
        return outcome
    }

    /// Always to the branch of the same name: a task made from origin/main often follows main, and must not land there.
    public static func push(_ copy: WorkingCopy) -> GitOutcome {
        guard let branch = copy.branch, let remote = copy.remote, let now = WorkingCopyScanner.read(copy.folder),
              now.branch == branch, now.head == copy.head, now.remote == remote else { return .changedMeanwhile }
        let outcome = run(["push", "--set-upstream", remote, "refs/heads/\(branch):refs/heads/\(branch)"], in: copy.folder)
        if case .failed(let words) = outcome, words.contains("[rejected]"), words.contains("fetch first") || words.contains("non-fast-forward") {
            return .serverIsAhead
        }
        return explain(outcome, remote: remote, in: copy.folder, pushing: true)
    }

    /// Asks the server for news, and moves the branch forward when that needs no merge.
    public static func update(_ copy: WorkingCopy) -> GitOutcome {
        guard let branch = copy.branch, let remote = copy.remote else { return .changedMeanwhile }
        let fetched = run(["fetch", remote], in: copy.folder, timeout: 180)
        guard fetched == .done else { return explain(fetched, remote: remote, in: copy.folder, pushing: false) }
        guard let now = WorkingCopyScanner.read(copy.folder), now.branch == branch, !now.isUnfinished else { return .changedMeanwhile }
        if now.behind == 0 { return .done }
        if now.ahead > 0 { return .diverged }
        // Git refuses when this would overwrite a file that is not committed.
        return run(["merge", "--ff-only", "--no-overwrite-ignore", "refs/remotes/\(remote)/\(branch)"], in: copy.folder)
    }

    /// Moves the folder to another branch. Open work comes along; when it is in the way, git's refusal is the answer.
    public static func switchTo(_ branch: Branch, in copy: WorkingCopy) -> GitOutcome {
        // A detached folder is allowed here: switching is the way out of it.
        guard let now = WorkingCopyScanner.read(copy.folder), now.branch == copy.branch, now.head == copy.head,
              !now.isUnfinished else { return .changedMeanwhile }
        // A detached folder whose commits no branch or tag holds would lose them from every list.
        if now.branch == nil, !now.head.isEmpty {
            let keeping = try? Shell.git(["for-each-ref", "--count=1", "--contains", now.head, "refs/heads", "refs/remotes", "refs/tags"], in: copy.folder)
            guard let keeping, !keeping.trimmed.isEmpty else { return .wouldLoseCommits }
        }
        // A file ignored here may be tracked on the other side, such as the user's own .env: git must refuse, not replace it.
        // "-Cmain" can be the name of a branch, and to git it means "start main over from here".
        guard !branch.name.hasPrefix("-") else { return .failed("fatal: invalid branch name: \(branch.name)") }
        guard let remote = branch.remote else { return run(["switch", "--no-guess", "--no-overwrite-ignore", branch.name], in: copy.folder) }
        // What lives only on the server needs a local twin that keeps following it.
        return run(["switch", "--no-guess", "--no-overwrite-ignore", "--create", branch.name, "--track", "refs/remotes/\(remote)/\(branch.name)"], in: copy.folder)
    }

    /// Starts a new branch where the folder is now, with the open work kept.
    public static func create(_ name: String, in copy: WorkingCopy) -> GitOutcome {
        guard let now = WorkingCopyScanner.read(copy.folder), now.branch == copy.branch, now.head == copy.head,
              !now.isUnfinished else { return .changedMeanwhile }
        // Git knows its own rules best, and its words are the ones to show.
        if case .failed(let words) = run(["check-ref-format", "--branch", name], in: copy.folder) { return .failed(words) }
        // Without --no-track the new branch would aim for wherever the old one is pushed.
        return run(["switch", "--no-track", "--create", name], in: copy.folder)
    }

    private static func run(_ arguments: [String], in folder: URL, timeout: Double = 900) -> GitOutcome {
        // Hooks and sign-in helpers need the tools from the user's own shell. Nobody is there to answer an editor or a prompt.
        // The words are read by Prune, so they must be English whatever the Mac is set to.
        var environment = ["GIT_TERMINAL_PROMPT": "0", "GIT_EDITOR": "true", "LANGUAGE": "en"]
        if let path = Shell.userPath { environment["PATH"] = path }
        do {
            let result = try Shell.execute("/usr/bin/git", ["--literal-pathspecs"] + arguments, in: folder, environment: environment, timeout: timeout)
            if result.status == 0 { return .done }
            return .failed(clean(result.stderr.trimmed.isEmpty ? result.stdout : result.stderr))
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    /// A push or an update that failed only for want of a sign-in, or of a connection, says so.
    /// Everything else keeps git's own words.
    static func explain(_ outcome: GitOutcome, remote: String, in folder: URL, pushing: Bool) -> GitOutcome {
        guard case .failed(let words) = outcome else { return outcome }
        if words.contains("Could not resolve host") || words.contains("Could not resolve hostname") { return .offline }
        let arguments = ["remote", "get-url"] + (pushing ? ["--push"] : []) + [remote]
        guard let address = try? Shell.git(arguments, in: folder),
              let signIn = SignIn.needed(words: words, remoteAddress: address.trimmed) else { return outcome }
        return .notSignedIn(signIn)
    }

    /// An address may carry a password or token, which must not show on screen.
    static func clean(_ words: String) -> String {
        words.trimmed.replacingOccurrences(of: "://[^/@\\s]+@", with: "://", options: .regularExpression)
    }
}
