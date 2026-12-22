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
