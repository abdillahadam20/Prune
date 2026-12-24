import Foundation
import Security

/// Reads what apps have put in the startup folders. macOS keeps the list of apps that open at login to itself,
/// and what comes with macOS lives elsewhere and is left out.
public enum StartupScanner {
    public static func folders(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> [(url: URL, kind: StartupItem.Kind)] {
        [(home.appendingPathComponent("Library/LaunchAgents"), .own),
         (URL(fileURLWithPath: "/Library/LaunchAgents"), .everyone),
         (URL(fileURLWithPath: "/Library/LaunchDaemons"), .system)]
    }

    public static func scan(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                            folders: [(url: URL, kind: StartupItem.Kind)]? = nil,
                            isOn: (String, StartupItem.Kind) -> Bool? = isLoaded) -> [StartupItem] {
        (folders ?? Self.folders(home: home)).flatMap { folder, kind -> [StartupItem] in
            let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            return files.filter { $0.pathExtension == "plist" }.compactMap { item(at: $0, kind, home: home, isOn: isOn) }
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func item(at file: URL, _ kind: StartupItem.Kind, home: URL, isOn: (String, StartupItem.Kind) -> Bool?) -> StartupItem? {
        guard let data = try? Data(contentsOf: file),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let label = info["Label"] as? String, !label.isEmpty
        else { return nil }
        let arguments = info["ProgramArguments"] as? [String] ?? []
        let path = info["Program"] as? String ?? arguments.first
        let program = path.flatMap { $0.hasPrefix("/") ? URL(fileURLWithPath: $0).standardizedFileURL : nil }
        // Looking into these makes macOS ask the user for permission.
        let mayLook = program.map { !isGuarded($0, home: home) } ?? false
        let app = program.flatMap(app(around:))
        return StartupItem(file: file, label: label, name: name(app: app, program: program, label: label), kind: kind,
                           command: arguments.isEmpty ? path ?? "" : arguments.joined(separator: " "), program: program, app: app,
                           // Apple signs the shell, but not the script it runs.
                           maker: mayLook && !isRunner(program) ? program.flatMap(maker(of:)) : nil,
                           startsRightAway: info["RunAtLoad"] as? Bool == true || keepsRunning(info["KeepAlive"]), isOn: isOn(label, kind),
                           isOrphan: mayLook && program.map { !FileManager.default.fileExists(atPath: $0.path) } == true)
    }

    /// A dictionary holds conditions, so then it may also stay off.
    private static func keepsRunning(_ value: Any?) -> Bool { value as? Bool == true }

    static func isGuarded(_ url: URL, home: URL) -> Bool {
        url.path.hasPrefix("/Volumes/") || url.path.hasPrefix("/Network/")
            || ["Desktop", "Documents", "Downloads", "Library/Mobile Documents", "Library/CloudStorage", "Library/Containers", "Library/Group Containers"]
                .contains { url.path.hasPrefix(home.appendingPathComponent($0).path + "/") }
    }

    // MARK: Name

    /// These run something else, so their own name says nothing.
    private static let runners: Set<String> = ["sh", "bash", "zsh", "env", "open", "osascript", "python", "python3", "node", "bun", "deno", "ruby", "perl", "java", "launchctl", "caffeinate"]

    private static func isRunner(_ program: URL?) -> Bool { program.map { runners.contains($0.lastPathComponent) } ?? false }

    static func name(app: URL?, program: URL?, label: String) -> String {
        if let app { return app.deletingPathExtension().lastPathComponent }
        guard let program, !isRunner(program) else { return label }
        return program.lastPathComponent
    }

    /// The outermost one: a helper app inside an app belongs to that app.
    static func app(around program: URL) -> URL? {
        let parts = program.pathComponents
        guard let end = parts.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return URL(fileURLWithPath: NSString.path(withComponents: Array(parts[...end])))
    }

    // MARK: Maker

    /// The name on the certificate, read without checking whether the signature still holds.
    private static func maker(of program: URL) -> String? {
        var code: SecStaticCode?
        var info: CFDictionary?
        guard SecStaticCodeCreateWithPath(program as CFURL, [], &code) == errSecSuccess, let code,
              SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let certificates = (info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate], let first = certificates.first
        else { return nil }
        return SecCertificateCopySubjectSummary(first).flatMap { maker(certificate: $0 as String) }
    }

    /// "Developer ID Application: Sample Inc. (AB12CD34EF)" becomes "Sample Inc."
    static func maker(certificate: String) -> String? {
        if certificate.hasSuffix("Software Signing") { return "Apple" }
        guard let match = certificate.firstMatch(of: /^[^:]+: (.+?)(?: \([A-Z0-9]{10}\))?$/) else { return nil }
        return String(match.1)
    }

    // MARK: On or off

    public static func isLoaded(_ label: String, _ kind: StartupItem.Kind) -> Bool? {
        let domain = kind == .system ? "system" : "gui/\(getuid())"
        guard let result = try? Shell.execute("/bin/launchctl", ["print", "\(domain)/\(label)"], timeout: 5) else { return nil }
        switch result.status {
        case 0: return true
        // "Could not find service"
        case 113: return false
        default: return nil
        }
    }
}
