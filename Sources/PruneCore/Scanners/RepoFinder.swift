import Foundation

/// Finds git repositories under a folder. Linked worktrees are not returned here:
/// `git worktree list` on their main repo finds them, wherever they live.
public enum RepoFinder {
    /// Folders that hold dependencies, caches, media or app data, never a repo someone works in.
    public static let skippedNames: Set<String> = [
        "Library", "Applications", "Movies", "Music", "Pictures", ".Trash",
        "node_modules", "vendor", "Pods", "DerivedData", ".build", "build", "dist", "target",
        ".next", ".nuxt", ".venv", "venv", "__pycache__",
        ".cache", ".npm", ".pnpm-store", ".yarn", ".gradle", ".m2", ".cargo", ".rustup",
        ".nvm", ".bun", ".deno", ".cocoapods", ".android", ".docker", ".orbstack", ".colima",
        ".local", ".vscode", ".cursor", ".claude",
    ]

    public static func repos(under root: URL, maxDepth: Int = 7) -> [URL] {
        var found: [URL] = []
        walk(root.standardizedFileURL, depth: 0, maxDepth: maxDepth, into: &found)
        return found.sorted { $0.path < $1.path }
    }

    private static let keys: [URLResourceKey] = [.isDirectoryKey, .isSymbolicLinkKey, .isPackageKey]

    private static func walk(_ dir: URL, depth: Int, maxDepth: Int, into found: inout [URL]) {
        var isDirectory: ObjCBool = false
        if FileManager.default.fileExists(atPath: dir.appendingPathComponent(".git").path, isDirectory: &isDirectory) {
            // A .git file marks a linked worktree or a submodule: its main repo covers it.
            if isDirectory.boolValue { found.append(dir) }
            return
        }
        guard depth < maxDepth,
              let children = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys)
        else { return }
        for child in children where !skippedNames.contains(child.lastPathComponent) {
            guard let values = try? child.resourceValues(forKeys: Set(keys)),
                  values.isDirectory == true, values.isSymbolicLink != true, values.isPackage != true
            else { continue }
            walk(child, depth: depth + 1, maxDepth: maxDepth, into: &found)
        }
    }
}
