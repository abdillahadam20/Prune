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
    /// Git must never take the index lock behind the user's back or wait for a password.
    static let gitEnvironment = ["GIT_OPTIONAL_LOCKS": "0", "GIT_TERMINAL_PROMPT": "0"]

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

    public static func git(_ arguments: [String], in directory: URL) throws -> String {
        try run("/usr/bin/git", arguments, in: directory, environment: gitEnvironment)
    }

    /// For git commands that answer yes or no through their exit status.
    public static func gitSucceeds(_ arguments: [String], in directory: URL) -> Bool {
        (try? execute("/usr/bin/git", arguments, in: directory, environment: gitEnvironment).status) == 0
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
