import Foundation

/// Search and grouping rules for the project picker.
public enum ProjectSearch {
    /// Whether a tool put this project here: one of the folders on the way from home starts with a dot, such as ~/.oh-my-zsh.
    public static func isFromTool(_ repo: URL, home: URL) -> Bool {
        let inner = innerComponents(of: repo, home: home)
        guard inner != nil else { return false }
        return inner!.contains { $0.hasPrefix(".") }
    }

    /// Every word of the query must appear somewhere in the text. Ignores case and accents. An empty query matches everything.
    public static func matches(_ text: String, query: String) -> Bool {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return true }
        let folded = text.foldedForSearch
        return words.allSatisfy { folded.contains(String($0).foldedForSearch) }
    }

    /// The path parts after home, the project's own folder last; nil when the repo is not inside home.
    private static func innerComponents(of repo: URL, home: URL) -> [String]? {
        let parts = repo.standardizedFileURL.pathComponents
        let root = home.standardizedFileURL.pathComponents
        guard parts.count >= root.count, Array(parts.prefix(root.count)) == root else { return nil }
        return Array(parts.dropFirst(root.count))
    }
}

private extension String {
    /// Lowercase, without accents, so "Café" and "cafe" compare equal.
    var foldedForSearch: String {
        folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }
}
