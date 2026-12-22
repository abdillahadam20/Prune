import Foundation
import Testing
@testable import PruneCore

@Test func toolProjectsAreThoseBehindAHiddenFolder() {
    let home = URL(fileURLWithPath: "/Users/me")
    for path in ["/Users/me/.oh-my-zsh", "/Users/me/.claude/plugins/x", "/Users/me/a/.b/c", "/Users/me/Sites/.hidden-project"] {
        #expect(ProjectSearch.isFromTool(URL(fileURLWithPath: path), home: home), "\(path)")
    }
    for path in ["/Users/me/Sites/shop", "/Volumes/.x/shop"] {
        #expect(!ProjectSearch.isFromTool(URL(fileURLWithPath: path), home: home), "\(path)")
    }
}

@Test func aHomeWithADotFolderItselfIsNotATool() {
    let home = URL(fileURLWithPath: "/Users/.me")
    #expect(!ProjectSearch.isFromTool(URL(fileURLWithPath: "/Users/.me/shop"), home: home))
    #expect(ProjectSearch.isFromTool(URL(fileURLWithPath: "/Users/.me/.cache/shop"), home: home))
}

@Test func everyQueryWordMustAppear() {
    #expect(ProjectSearch.matches("~/Sites/web/Shop", query: "shop web"))
    #expect(ProjectSearch.matches("~/Sites/web/Shop", query: "WEB"))
    #expect(!ProjectSearch.matches("~/Sites/web/Shop", query: "shp"))
    #expect(!ProjectSearch.matches("~/Sites/web/Shop", query: "shop blog"))
}

@Test func anEmptyQueryMatchesEverything() {
    #expect(ProjectSearch.matches("anything", query: ""))
    #expect(ProjectSearch.matches("anything", query: "   "))
    #expect(ProjectSearch.matches("", query: ""))
}

@Test func caseAndAccentsAreIgnored() {
    #expect(ProjectSearch.matches("Café", query: "cafe"))
    #expect(ProjectSearch.matches("cafe", query: "CAFÉ"))
}
