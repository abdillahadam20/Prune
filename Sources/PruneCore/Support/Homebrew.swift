import Foundation

/// An app that Homebrew installed. Homebrew keeps a record of it, so it has to do the removing.
public struct HomebrewCask: Equatable, Sendable {
    public var name: String
    /// The Homebrew that has it: /opt/homebrew, or /usr/local on Intel.
    public var prefix: URL

    public init(name: String, prefix: URL) {
        self.name = name
        self.prefix = prefix
    }

    /// For the Terminal, when Prune cannot do it.
    public var command: String { "brew uninstall --cask " + name }

    // MARK: What removing it takes

    /// Parts that go without a password and touch only the app itself.
    private static let simpleParts: Set<String> = [
        "app", "binary", "manpage", "bash_completion", "zsh_completion", "fish_completion", "generate_completions_from_executable",
        "uninstall", "zap", "preflight_steps", "postflight_steps",
    ]
    private static let simpleSteps: Set<String> = ["quit", "signal", "launchctl", "script", "on_upgrade"]

    /// False when it takes a password, removes more than this one app, or cannot be told.
    var isSimple: Bool {
        let receipt = prefix.appendingPathComponent("Caskroom/\(name)/.metadata/INSTALL_RECEIPT.json")
        guard let data = try? Data(contentsOf: receipt) else { return false }
        return Self.isSimple(receipt: data, prefix: prefix.path, isSystemService: Self.isSystemService)
    }

    static func isSimple(receipt: Data, prefix: String, isSystemService: (String) -> Bool) -> Bool {
        guard let record = try? JSONSerialization.jsonObject(with: receipt) as? [String: Any],
              record["uninstall_flight_blocks"] as? Bool == false,
              let artifacts = record["uninstall_artifacts"] as? [[String: Any]] else { return false }
        let parts = artifacts.flatMap { $0.map { (kind: $0.key, value: $0.value) } }
        guard parts.filter({ $0.kind == "app" }).count == 1 else { return false }
        return parts.allSatisfy { kind, value in
            guard simpleParts.contains(kind) else { return false }
            let options = (value as? [Any] ?? []).compactMap { $0 as? [String: Any] }
            if kind == "uninstall" { return options.allSatisfy { isSimple(steps: $0, isSystemService: isSystemService) } }
            if kind == "zap" { return true } // Never asked for.
            // A link outside Homebrew's own folder belongs to the system.
            return options.compactMap { $0["target"] as? String }.allSatisfy { !$0.hasPrefix("/") || $0.hasPrefix(prefix + "/") || $0.hasPrefix("/Applications/") }
        }
    }

    private static func isSimple(steps: [String: Any], isSystemService: (String) -> Bool) -> Bool {
        guard simpleSteps.isSuperset(of: steps.keys) else { return false }
        if let script = steps["script"], (script as? [String: Any]).map({ $0["sudo"] as? Bool == true }) ?? !(script is String) { return false }
        let services = (steps["launchctl"] as? [String]) ?? (steps["launchctl"] as? String).map { [$0] } ?? []
        return services.allSatisfy { !$0.contains("*") && !isSystemService($0) }
    }

    /// One that runs for the whole Mac takes a password to stop.
    private static func isSystemService(_ name: String) -> Bool {
        let files = ["/Library/LaunchAgents/", "/Library/LaunchDaemons/"].map { $0 + name + ".plist" }
        if files.contains(where: FileManager.default.fileExists) { return true }
        // 113: there is no such service.
        return (try? Shell.execute("/bin/launchctl", ["print", "system/" + name], timeout: 5).status) != 113
    }

    // MARK: Removing

    /// Lets Homebrew remove the app, which deletes it for good. Call it only from the Plan, after the user confirmed.
    /// No password, no force, no `--zap`, and nothing else that Homebrew might want to tidy up.
    func uninstall() -> Bool {
        let settings = ["NO_SUDO", "NO_AUTOREMOVE", "NO_AUTO_UPDATE", "NO_INSTALL_CLEANUP", "NO_ANALYTICS", "NO_ENV_HINTS", "NO_COLOR"]
        let brew = prefix.appendingPathComponent("bin/brew").path
        return (try? Shell.execute(brew, ["uninstall", "--cask", "--", name],
                                   environment: Dictionary(uniqueKeysWithValues: settings.map { ("HOMEBREW_" + $0, "1") }), timeout: 600).status) == 0
    }
}
