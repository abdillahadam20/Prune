import Foundation

/// Says what an ignored file is. It only explains: nothing is ticked or deleted because of it.
enum LocalFileScanner {
    private static let rebuilt: Set<String> = [
        ".output", ".angular", ".astro", ".docusaurus", ".dart_tool", ".nyc_output",
        "storybook-static", "playwright-report", "test-results",
    ]
    private static let tools: Set<String> = [".vscode", ".idea", ".zed", ".cursor", ".claude"]
    private static let keyEndings: Set<String> = ["pem", "key", "p8", "p12", "pfx", "jks", "keystore", "mobileprovision"]
    private static let keyNames: Set<String> = ["id_rsa", "id_ed25519", "id_ecdsa", "credentials.json"]

    /// `path` as git lists it, with a slash at the end of a folder.
    static func kind(of path: String, in folder: URL) -> LocalFile.Kind {
        let parts = path.split(separator: "/").map { $0.lowercased() }
        guard let name = parts.last else { return .unknown }
        let place = folder.appendingPathComponent(path)
        if path.hasSuffix("/") {
            if rebuilt.contains(name) || isNuxtContent(place, name) || isTauriSchemas(place, name) { return .rebuilt }
            // Claude Code can keep whole worktrees in its folder.
            if tools.contains(name) { return names(in: place).map { $0.contains("worktrees") } == false ? .tool : .unknown }
            return .unknown
        }
        let ending = name.split(separator: ".").last.map(String.init) ?? ""
        if name.hasPrefix(".env") || name.hasPrefix(".dev.vars") || ending == "env" { return .settings }
        if keyNames.contains(name) || keyEndings.contains(ending) { return .key }
        if ending.hasPrefix("sqlite") || ending == "db" { return .database }
        return parts.dropLast().contains(where: tools.contains) ? .tool : .unknown
    }

    /// Nuxt Content's copy of the pages. Anything else in .data can be a database someone filled.
    private static func isNuxtContent(_ place: URL, _ name: String) -> Bool {
        guard name == ".data", names(in: place) == ["content"],
              let files = names(in: place.appendingPathComponent("content")) else { return false }
        return !files.isEmpty && files.allSatisfy { $0.hasPrefix("contents.sqlite") }
    }

    /// Tauri writes schemas on every build. Its Android and Apple projects sit there too, and people edit those.
    private static func isTauriSchemas(_ place: URL, _ name: String) -> Bool {
        name == "gen" && names(in: place) == ["schemas"]
            && FileManager.default.fileExists(atPath: place.deletingLastPathComponent().appendingPathComponent("tauri.conf.json").path)
    }

    private static func names(in place: URL) -> Set<String>? {
        (try? FileManager.default.contentsOfDirectory(atPath: place.path)).map { Set($0).subtracting([".DS_Store"]) }
    }
}
