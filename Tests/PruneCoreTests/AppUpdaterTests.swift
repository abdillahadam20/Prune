import CryptoKit
import Foundation
import Testing
@testable import PruneCore

private func release(_ tag: String, digest: String? = "sha256:ABC", url: String = "https://github.com/a/Prune.dmg") -> Data {
    let digest = digest.map { "\"\($0)\"" } ?? "null"
    return Data(#"{"tag_name":"\#(tag)","assets":[{"name":"Prune.dmg","digest":\#(digest),"browser_download_url":"\#(url)"}]}"#.utf8)
}

@Test func offersOnlyNewerVersions() throws {
    #expect(try AppUpdater.read(release("v0.10.0"), current: "0.9.0")?.version == "0.10.0")
    #expect(try AppUpdater.read(release("v0.9.0"), current: "0.9.0") == nil)
    #expect(try AppUpdater.read(release("v0.8.9"), current: "0.9.0") == nil)
}

@Test func refusesAReleaseItCannotCheck() {
    #expect(throws: AppUpdater.Problem.noAnswer) { try AppUpdater.read(release("v2.0.0", digest: nil), current: "1.0.0") }
    #expect(throws: AppUpdater.Problem.noAnswer) { try AppUpdater.read(release("v2.0.0", url: "https://example.com/Prune.dmg"), current: "1.0.0") }
    #expect(throws: AppUpdater.Problem.noAnswer) { try AppUpdater.read(release("nightly"), current: "1.0.0") }
}

@Test func updatesOnlyAnInstalledApp() {
    #expect(throws: AppUpdater.Problem.notInstalled) { try AppUpdater.checkPlace(of: URL(fileURLWithPath: "/Volumes/Prune/Prune.app")) }
    #expect(throws: AppUpdater.Problem.notPermitted) { try AppUpdater.checkPlace(of: URL(fileURLWithPath: "/System/Applications/Prune.app")) }
}

/// A signed app that does nothing.
private func makeApp(_ box: Sandbox, _ path: String, version: String, id: String = "test.prune") throws -> URL {
    let app = box.folder(path)
    try box.write("\(path)/Contents/Info.plist", """
        <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>\(id)</string>\
        <key>CFBundleExecutable</key><string>Prune</string><key>CFBundleShortVersionString</key><string>\(version)</string></dict></plist>
        """)
    try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
    try FileManager.default.copyItem(atPath: "/usr/bin/true", toPath: app.path + "/Contents/MacOS/Prune")
    _ = try Shell.run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])
    return app
}

private func version(_ app: URL) -> String? {
    NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
}

@Test func swapsTheAppOnlyWhenEverythingMatches() throws {
    let box = try Sandbox()
    defer { box.remove() }
    let app = try makeApp(box, "Applications/Prune.app", version: "1.0.0")
    _ = try makeApp(box, "stage/Prune.app", version: "2.0.0")
    let image = box.folder("Prune.dmg")
    _ = try Shell.run("/usr/bin/hdiutil", ["create", "-quiet", "-volname", "Prune", "-srcfolder", box.folder("stage").path, "-format", "UDZO", image.path])
    let sha = SHA256.hash(data: try Data(contentsOf: image)).map { String(format: "%02x", $0) }.joined()
    func update(_ version: String, _ sha: String) -> AppUpdate { AppUpdate(version: version, download: image, sha256: sha) }

    #expect(throws: AppUpdater.Problem.damaged) { try AppUpdater.replace(app, with: image, update("2.0.0", "00")) }
    #expect(throws: AppUpdater.Problem.damaged) { try AppUpdater.replace(app, with: image, update("3.0.0", sha)) }
    let other = try makeApp(box, "Applications/Other.app", version: "1.0.0", id: "test.other")
    #expect(throws: AppUpdater.Problem.damaged) { try AppUpdater.replace(other, with: image, update("2.0.0", sha)) }
    #expect(version(app) == "1.0.0" && version(other) == "1.0.0")

    try AppUpdater.replace(app, with: image, update("2.0.0", sha))
    #expect(version(app) == "2.0.0")
    #expect(try FileManager.default.contentsOfDirectory(atPath: box.folder("Applications").path).sorted() == ["Other.app", "Prune.app"])
}
