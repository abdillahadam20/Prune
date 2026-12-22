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

    public static func execute(_ executable: String, _ arguments: [String], in directory: URL? = nil,
                               environment: [String: String] = [:]) throws -> ShellResult {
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
        try process.run()
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return ShellResult(status: process.terminationStatus,
                           stdout: String(decoding: data, as: UTF8.self),
                           stderr: String(decoding: errData, as: UTF8.self))
    }

    public static func run(_ executable: String, _ arguments: [String], in directory: URL? = nil,
                           environment: [String: String] = [:]) throws -> String {
        let result = try execute(executable, arguments, in: directory, environment: environment)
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
