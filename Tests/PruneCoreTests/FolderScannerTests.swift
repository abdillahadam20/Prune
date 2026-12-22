import Foundation
import Testing
@testable import PruneCore

@Test func findsFoldersWorkedOnWithoutGit() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    func age(_ path: String, days: Double) throws {
        try FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-days * 86400)],
                                              ofItemAtPath: box.folder(path).path)
    }
    try box.write("Documents/Thesis/chapters/one.docx")
    try age("Documents/Thesis/chapters/one.docx", days: 3)
    try box.write("Documents/Thesis/notes.txt")
    try age("Documents/Thesis/notes.txt", days: 1)
    try box.write("Documents/Thesis/~$one.docx")
    try box.write("Documents/Thesis/old.txt")
    try age("Documents/Thesis/old.txt", days: 90)
    // Old, only hidden or dependency files, or git: none of these are listed.
    try box.write("Documents/Taxes/2020.pdf")
    try age("Documents/Taxes/2020.pdf", days: 400)
    try box.write("Documents/Site/node_modules/a.js")
    try box.write("Documents/Code/app/main.swift")
    // Loose files count on the Desktop, but not in Downloads.
    try box.write("Desktop/todo.txt")
    try age("Desktop/todo.txt", days: 2)
    try box.write("Downloads/setup.zip")
    try FileManager.default.createSymbolicLink(at: box.folder("Desktop/link"), withDestinationURL: box.folder("Documents/Taxes"))

    let found = await FolderScanner.scan(home: box.root, repos: [box.folder("Documents/Code/app")])

    #expect(found.map(\.url.lastPathComponent) == ["Thesis", "Desktop"])
    #expect(found.first?.files.map(\.path) == ["notes.txt", "chapters/one.docx"])
    #expect(found.map(\.isLoose) == [false, true])
    #expect(found.allSatisfy { $0.bytes > 0 })
}

@Test func tellsGitAndPlainFoldersApartInAChosenFolder() async throws {
    let box = try Sandbox()
    defer { box.remove() }
    try box.write("Clients/Shop/readme.txt")
    try box.git(["init", "-q", "-b", "main"], in: "Clients/Shop")
    try box.commit("a.txt", in: "Clients/Shop")
    try box.git(["worktree", "add", "-q", "-b", "fix/total", "../Shop-fix"], in: "Clients/Shop")
    try box.write("Clients/Proposal/draft.docx")
    try box.write("Clients/Old photos/one.jpg")
    let old = Date().addingTimeInterval(-120 * 86400)
    try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: box.folder("Clients/Old photos/one.jpg").path)
    try box.write("Clients/notes.txt")
    try FileManager.default.createDirectory(at: box.folder("Clients/Empty"), withIntermediateDirectories: true)

    let found = await FolderScanner.scan(chosen: box.folder("Clients"), home: box.root)

    #expect(found.isReachable)
    // The worktree next to the project is a task, so it is neither a project nor a plain folder here.
    #expect(found.repos.map { URL(fileURLWithPath: $0.worktree.path).lastPathComponent } == ["Shop"])
    #expect(Set(found.folders.map(\.url.lastPathComponent)) == ["Proposal", "Clients", "Old photos"])
    #expect(found.folders.last?.url.lastPathComponent == "Old photos")
    #expect(found.folders.last?.files == [])
    #expect(found.folders.last?.latest.path == "one.jpg")

    let project = await FolderScanner.scan(chosen: box.folder("Clients/Shop"), home: box.root)
    #expect(project.repos.count == 1 && project.folders.isEmpty)
    let gone = await FolderScanner.scan(chosen: box.folder("Missing"), home: box.root)
    #expect(!gone.isReachable)
}
