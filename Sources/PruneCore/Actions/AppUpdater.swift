import CryptoKit
import Foundation

public struct AppUpdate: Equatable, Sendable {
    public let version: String
    let download: URL
    /// GitHub's own fingerprint of the file, in hex.
    let sha256: String
}

/// Replaces Prune with a newer release. Goes online only when called.
public enum AppUpdater {
    public enum Problem: Error, Equatable, Sendable {
        case offline, noAnswer
        /// The file is not what the release says it is.
        case damaged
        /// Opened from the disk image, or from a copy macOS made: there is nothing to replace.
        case notInstalled
        case notPermitted
    }

    public static let releasePage = URL(string: "https://github.com/abdillahadam20/Prune/releases/latest")!
    private static let latest = URL(string: "https://api.github.com/repos/abdillahadam20/Prune/releases/latest")!

    /// Nil when this version is the newest.
    public static func check(current: String) async throws(Problem) -> AppUpdate? {
        var request = URLRequest(url: latest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let answer: (Data, URLResponse)
        do { answer = try await URLSession.shared.data(for: request) } catch { throw .offline }
        guard (answer.1 as? HTTPURLResponse)?.statusCode == 200 else { throw .noAnswer }
        return try read(answer.0, current: current)
    }

    static func read(_ data: Data, current: String) throws(Problem) -> AppUpdate? {
        struct Release: Decodable {
            struct Asset: Decodable {
                let name: String
                let digest: String?
                let browser_download_url: URL
            }
            let tag_name: String
            let assets: [Asset]
        }
        guard let release = try? JSONDecoder().decode(Release.self, from: data) else { throw .noAnswer }
        let version = release.tag_name.hasPrefix("v") ? String(release.tag_name.dropFirst()) : release.tag_name
        guard version.wholeMatch(of: /\d+(\.\d+)*/) != nil else { throw .noAnswer }
        guard version.compare(current, options: .numeric) == .orderedDescending else { return nil }
        guard let file = release.assets.first(where: { $0.name == "Prune.dmg" }),
              file.browser_download_url.scheme == "https", file.browser_download_url.host() == "github.com",
              let digest = file.digest, digest.hasPrefix("sha256:")
        else { throw .noAnswer }
        return AppUpdate(version: version, download: file.browser_download_url, sha256: String(digest.dropFirst(7)).lowercased())
    }

    /// Downloads the update, waits for `ready`, and puts it in the place of `app`, which may be running. The caller opens it again.
    public static func install(_ update: AppUpdate, over app: URL, when ready: @MainActor () async -> Void) async throws(Problem) {
        try checkPlace(of: app)
        let file: URL, response: URLResponse
        do { (file, response) = try await URLSession.shared.download(from: update.download) } catch { throw .offline }
        defer { try? FileManager.default.removeItem(at: file) }
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw .noAnswer }
        await ready()
        let result = await Task.detached(priority: .userInitiated) { () -> Problem? in
            do throws(Problem) { try replace(app, with: file, update) } catch { return error }
            return nil
        }.value
        if let result { throw result }
    }

    /// A release, and not a copy someone built.
    public static func isRelease(_ app: URL) async -> Bool { await Task.detached { isSignedByUs(app) }.value }

    private static func isSignedByUs(_ app: URL) -> Bool {
        let ours = #"-R=identifier "io.github.abdillahadam20.prune" and certificate leaf = H"41ac90748daafa80e6ebae19317ea343c279cfef""#
        return (try? Shell.run("/usr/bin/codesign", ["--verify", "--strict", ours, app.path], timeout: 60)) != nil
    }

    static func checkPlace(of app: URL) throws(Problem) {
        let path = app.path
        guard app.pathExtension == "app", !path.hasPrefix("/Volumes/"), !path.contains("/AppTranslocation/") else { throw .notInstalled }
        guard FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path) else { throw .notPermitted }
    }

    /// Checks everything before the old app is touched; the swap itself is one step, so there is always a working app.
    static func replace(_ app: URL, with image: URL, _ update: AppUpdate) throws(Problem) {
        guard let data = try? Data(contentsOf: image, options: .mappedIfSafe),
              SHA256.hash(data: data).map({ String(format: "%02x", $0) }).joined() == update.sha256
        else { throw .damaged }

        let files = FileManager.default
        // On the same disk as the app, or the swap would be a slow copy that can stop halfway.
        guard let work = try? files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true) else { throw .notPermitted }
        defer { try? files.removeItem(at: work) }
        let disk = work.appendingPathComponent("disk"), new = work.appendingPathComponent("Prune.app")
        do {
            try files.createDirectory(at: disk, withIntermediateDirectories: true)
            _ = try Shell.run("/usr/bin/hdiutil", ["attach", "-quiet", "-nobrowse", "-readonly", "-mountpoint", disk.path, image.path], timeout: 60)
        } catch { throw .damaged }
        let copied = (try? files.copyItem(at: disk.appendingPathComponent("Prune.app"), to: new)) != nil
        _ = try? Shell.run("/usr/bin/hdiutil", ["detach", "-quiet", "-force", disk.path], timeout: 30)

        guard copied, let info = NSDictionary(contentsOf: new.appendingPathComponent("Contents/Info.plist")),
              info["CFBundleShortVersionString"] as? String == update.version,
              let id = info["CFBundleIdentifier"] as? String,
              id == NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleIdentifier"] as? String,
              (try? Shell.run("/usr/bin/codesign", ["--verify", "--deep", "--strict", new.path], timeout: 60)) != nil
        else { throw .damaged }
        // Someone who got into the GitHub account still does not have the certificate. A copy built from source has none either.
        if isSignedByUs(app), !isSignedByUs(new) { throw .damaged }
        do { _ = try files.replaceItemAt(app, withItemAt: new, options: .usingNewMetadataOnly) } catch { throw .notPermitted }
    }
}
