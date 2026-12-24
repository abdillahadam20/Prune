import Foundation
import Testing
@testable import PruneCore

private func agent(_ box: Sandbox, _ file: String, _ info: [String: Any]) throws {
    let data = try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
    try box.write("Library/LaunchAgents/" + file, String(decoding: data, as: UTF8.self))
}

private func scan(_ box: Sandbox, isOn: Bool? = true) -> [StartupItem] {
    StartupScanner.scan(home: box.root, folders: [(box.folder("Library/LaunchAgents"), .own), (box.folder("missing"), .system)]) { _, _ in isOn }
}

@Test func readsWhatStartsWithTheMac() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Applications/Paint.app/Contents/Library/Helper.app/Contents/MacOS/Helper")
    let helper = box.folder("Applications/Paint.app/Contents/Library/Helper.app/Contents/MacOS/Helper").path
    try agent(box, "a.plist", ["Label": "dev.sample.paint.helper", "ProgramArguments": [helper, "--quiet"], "RunAtLoad": true])
    try agent(box, "b.plist", ["Label": "dev.sample.backup", "ProgramArguments": ["/bin/sh", "-c", "true"], "StartInterval": 60])
    try agent(box, "c.plist", ["Label": "dev.sample.gone", "Program": box.folder("tools/syncer").path, "KeepAlive": true])
    try agent(box, "no-label.plist", ["Program": "/bin/date"])
    try agent(box, "d.plist", ["Label": "dev.sample.zz", "Program": "/bin/date"])
    try box.write("Library/LaunchAgents/broken.plist", "x")
    try box.write("Library/LaunchAgents/notes.txt")

    let items = scan(box)
    #expect(items.map(\.name) == ["date", "dev.sample.backup", "Paint", "syncer"])
    #expect(items[0].maker == "Apple")
    let paint = items[2]
    #expect(paint.app?.lastPathComponent == "Paint.app" && paint.command == helper + " --quiet" && paint.startsRightAway && !paint.isOrphan)
    #expect(paint.maker == nil && paint.isOn == true)
    #expect(!items[1].startsRightAway && items[1].maker == nil && !items[1].isOrphan)
    #expect(items[3].isOrphan && items[3].startsRightAway)
    #expect(scan(box, isOn: nil).allSatisfy { $0.isOn == nil })
}

@Test func neverLooksWhereMacOSWouldAsk() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try agent(box, "a.plist", ["Label": "dev.sample.script", "Program": box.folder("Documents/tool").path])
    // Not there, but Prune did not look, so it does not say so.
    #expect(scan(box).first?.isOrphan == false)
    let home = URL(fileURLWithPath: "/Users/dina")
    #expect(StartupScanner.isGuarded(URL(fileURLWithPath: "/Volumes/Work/tool"), home: home))
    #expect(!StartupScanner.isGuarded(URL(fileURLWithPath: "/Users/dina/Documents-old/tool"), home: home))
}

@Test func namesTheMakerFromTheCertificate() {
    #expect(StartupScanner.maker(certificate: "Developer ID Application: Sample Inc. (AB12CD34EF)") == "Sample Inc.")
    #expect(StartupScanner.maker(certificate: "Developer ID Application: Sample, LLC (U.S.) (AB12CD34EF)") == "Sample, LLC (U.S.)")
    #expect(StartupScanner.maker(certificate: "Software Signing") == "Apple" && StartupScanner.maker(certificate: "macOS Software Signing") == "Apple")
    #expect(StartupScanner.maker(certificate: "something") == nil)
}

@Test func searchesOnlyForTheNameAndMaker() {
    var item = StartupItem(file: URL(fileURLWithPath: "/Users/dina/Library/LaunchAgents/a.plist"), label: "a", name: "Paint & Draw+", kind: .own,
                           command: "/Users/dina/x", program: nil, app: nil, maker: "Sample Inc.", startsRightAway: true, isOn: nil, isOrphan: false)
    #expect(item.search.absoluteString == "https://www.google.com/search?q=Paint%20%26%20Draw%2B%20Sample%20Inc%2E")
    item.maker = nil
    #expect(!item.search.absoluteString.contains("dina") && item.search.absoluteString.hasSuffix("Draw%2B"))
}

@Test func asksMacOSWhetherSomethingRuns() {
    #expect(StartupScanner.isLoaded("dev.sample.surely-not-there", .own) == false)
}
