import Foundation

public struct ShellError: Error, CustomStringConvertible {
    public let command: String
    public let status: Int32
    public let stderr: String
    public var description: String { "\(command) exited \(status): \(stderr)" }
}

public struct ShellResult: Sendable {
    public let status: Int32
    public let stdout: String
    public let stderr: String
}

public enum Shell {
    /// Git must never take the index lock behind the user's back, wait for a password, or go online:
    /// a project can name the program that git would fetch missing files with.
    static let gitEnvironment = ["GIT_OPTIONAL_LOCKS": "0", "GIT_TERMINAL_PROMPT": "0", "GIT_NO_LAZY_FETCH": "1", "GIT_ALLOW_PROTOCOL": "none",
                                 // In some languages git leaves out settings whose names are not proper text, instead of listing them.
                                 "LC_ALL": "C"]

    /// Written by one thread, read after it is done.
    private final class Collected: @unchecked Sendable { var data = Data() }

    private static let timer = DispatchQueue(label: "prune.shell.timeout")

    /// The PATH the user has in a terminal. Apps started from Finder get a bare one, without Homebrew or node.
    static let userPath: String? = {
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let mark = "prune-path="
        // Start-up files may print things of their own.
        let output = try? execute(shell, ["-ilc", "echo; echo \(mark)$(printenv PATH)"], timeout: 10).stdout
        return output?.split(separator: "\n").last { $0.hasPrefix(mark) }.map { String($0.dropFirst(mark.count)) }.flatMap { $0.isEmpty ? nil : $0 }
    }()

    /// With a timeout in seconds, a command that takes longer is stopped and counts as failed.
    public static func execute(_ executable: String, _ arguments: [String], in directory: URL? = nil,
                               environment: [String: String] = [:], timeout: Double? = nil) throws -> ShellResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = directory
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
        }
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let id = process.processIdentifier
        let stop = DispatchWorkItem { kill(id, SIGTERM) }
        if let timeout { timer.asyncAfter(deadline: .now() + timeout, execute: stop) }
        defer { stop.cancel() }
        // Both at once: a program that fills one pipe while the other is being read would wait forever.
        let errors = Collected()
        let reading = DispatchSemaphore(value: 0)
        // A thread of its own: the shared pool may be full of scans that are waiting right here.
        let errorPipe = err.fileHandleForReading
        Thread.detachNewThread {
            errors.data = errorPipe.readDataToEndOfFile()
            reading.signal()
        }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        reading.wait()
        process.waitUntilExit()
        return ShellResult(status: process.terminationStatus,
                           stdout: String(decoding: data, as: UTF8.self),
                           stderr: String(decoding: errors.data, as: UTF8.self))
    }

    public static func run(_ executable: String, _ arguments: [String], in directory: URL? = nil,
                           environment: [String: String] = [:], timeout: Double? = nil) throws -> String {
        let result = try execute(executable, arguments, in: directory, environment: environment, timeout: timeout)
        guard result.status == 0 else {
            throw ShellError(command: ([executable] + arguments).joined(separator: " "),
                             status: result.status, stderr: result.stderr)
        }
        return result.stdout
    }

    /// Reads a project without starting any program the project itself names. A `.git` folder can come out of
    /// someone else's zip, and Prune looks at every project it finds without being asked.
    public static func git(_ arguments: [String], in directory: URL) throws -> String {
        try run("/usr/bin/git", guarded(arguments, in: directory), in: directory, environment: gitEnvironment)
    }

    /// For git commands that answer yes or no through their exit status.
    public static func gitSucceeds(_ arguments: [String], in directory: URL) -> Bool {
        (try? executeGit(arguments, in: directory).status) == 0
    }

    /// For git commands whose answer counts even when they fail.
    static func executeGit(_ arguments: [String], in directory: URL) throws -> ShellResult {
        try execute("/usr/bin/git", guarded(arguments, in: directory), in: directory, environment: gitEnvironment)
    }

    /// `git status --porcelain`, also for the projects inside this one. Git would look into those itself, with their settings.
    static func gitStatus(_ options: [String] = [], in folder: URL, depth: Int = 0) throws -> String {
        var status = try git(["status", "--porcelain", "--ignore-submodules=dirty"] + options, in: folder)
        guard FileManager.default.fileExists(atPath: folder.appendingPathComponent(".gitmodules").path) else { return status }
        let end = options.contains("-z") ? "\0" : "\n"
        for line in try git(["ls-files", "--stage", "-z"], in: folder).split(separator: "\0") where line.hasPrefix("160000 ") {
            guard let path = line.split(separator: "\t", maxSplits: 1).last.map(String.init) else { continue }
            let inner = folder.appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: inner.appendingPathComponent(".git").path) else { continue }
            // Deeper than anyone nests them, so perhaps made to go on forever. Not looked at means changed.
            let isChanged = try depth >= 5 || !gitStatus(in: inner, depth: depth + 1).isEmpty
            if isChanged, !status.components(separatedBy: end).contains(where: { $0.dropFirst(3) == path }) { status += " M \(path)\(end)" }
        }
        return status
    }

    private static let guards = ["-c", "core.fsmonitor=false", "-c", "core.hooksPath=/dev/null", "-c", "log.showSignature=false",
                                 // A diff of a project inside this one would start a second git, without these limits.
                                 "-c", "diff.submodule=short"]

    private static func guarded(_ arguments: [String], in directory: URL) throws -> [String] {
        // Only these hold files on disk against git's own copy, and so send them through filters.
        guard arguments.contains(where: ["status", "diff", "remove"].contains) else { return guards + arguments }
        var filters = try filterGuards(in: directory)
        // Git looks at the task it is about to remove, and that folder can have settings that the project itself does not show.
        if arguments.contains("remove"), let folder = arguments.last, FileManager.default.fileExists(atPath: folder) {
            filters += try filterGuards(in: URL(fileURLWithPath: folder))
        }
        return guards + filters + arguments
    }

    /// Switches off the filters a project brings along. Those the user set up for the whole Mac, such as Git LFS, stay.
    private static func filterGuards(in directory: URL) throws -> [String] {
        let wanted = #"^(filter\..*\.(clean|smudge|process)|lfs\.extension\..*)$"#
        let found = try execute("/usr/bin/git", ["config", "-z", "--show-scope", "--name-only", "--get-regexp", wanted], in: directory, environment: gitEnvironment)
        // 1 means there are none.
        guard found.status == 0 || found.status == 1 else { throw ShellError(command: "git config", status: found.status, stderr: found.stderr) }
        // Swift sees some different names as one, or as part of the word before them. A name missed here would run.
        guard found.stdout.utf8.allSatisfy({ $0 < 0x80 }) else { throw ShellError(command: "git config", status: 1, stderr: "a filter with an unusual name") }
        let words = found.stdout.split(separator: "\0", omittingEmptySubsequences: false).map(String.init)
        let settings = stride(from: 0, to: words.count - 1, by: 2).map { (isOwn: ["local", "worktree"].contains(words[$0]), key: words[$0 + 1]) }
        // An extension of the project's own would run through the user's LFS filter, so then none is used.
        let hasExtension = settings.contains { $0.isOwn && $0.key.hasPrefix("lfs.") }
        let names = Set(settings.filter { ($0.isOwn || hasExtension) && $0.key.hasPrefix("filter.") }
            .map { $0.key.dropFirst("filter.".count).split(separator: ".", omittingEmptySubsequences: false).dropLast().joined(separator: ".") })
        return try names.sorted().flatMap { name -> [String] in
            // Git would read such a name as another setting.
            guard !name.contains("=") else { throw ShellError(command: "git config", status: 1, stderr: "a filter with an unusual name") }
            return ["clean=", "smudge=", "process=", "required=false"].flatMap { ["-c", "filter.\(name).\($0)"] }
        }
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
