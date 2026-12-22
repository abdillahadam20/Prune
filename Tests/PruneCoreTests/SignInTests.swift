import Foundation
import Testing
@testable import PruneCore

/// The words git uses when a push or an update needs the user first.
private let couldNotReadUsername = "fatal: could not read Username for 'https://github.com': terminal prompts disabled"
private let authenticationFailed = "remote: Invalid username or token. Password authentication is not supported for Git operations.\nfatal: Authentication failed for 'https://github.com/a/b.git/'"
private let permissionDenied = "git@github.com: Permission denied (publickey).\nfatal: Could not read from remote repository.\n\nPlease make sure you have the correct access rights\nand the repository exists."
private let hostKeyFailed = "Host key verification failed.\nfatal: Could not read from remote repository."
private let noHost = "fatal: unable to access 'https://x.example/a.git/': Could not resolve host: x.example"

@Test func readsTheSignInAPushNeedsFromGitSWords() {
    let read = SignIn.needed(words:remoteAddress:)

    #expect(read(couldNotReadUsername, "https://github.com/a/b.git")
            == SignIn(service: .gitHub, need: .account, host: "github.com", usesSSH: false))
    #expect(read(permissionDenied, "git@github.com:a/b.git")
            == SignIn(service: .gitHub, need: .account, host: "github.com", usesSSH: true))
    #expect(read(permissionDenied, "ssh://git@github.com/a/b.git")?.usesSSH == true)
    #expect(read(authenticationFailed, "https://github.com/a/b.git")
            == SignIn(service: .gitHub, need: .account, host: "github.com", usesSSH: false))
    #expect(read(hostKeyFailed, "git@github.com:a/b.git")
            == SignIn(service: .gitHub, need: .trustServer, host: "github.com", usesSSH: true))
    // Nothing to do about a server that cannot be reached.
    #expect(read(noHost, "https://x.example/a.git") == nil)
    // A hook, or anything else git says, is not about signing in.
    #expect(read("lint failed", "https://github.com/a/b.git") == nil)
}

@Test func namesTheServerWithoutTheNameOrTokenInTheAddress() {
    // A second account often has its own SSH name.
    #expect(SignIn.needed(words: permissionDenied, remoteAddress: "git@github.com-work:a/b.git")?.host == "github.com")
    // A token in the address must never be shown.
    let token = SignIn.needed(words: authenticationFailed, remoteAddress: "https://me:secret@github.com/a/b.git")
    #expect(token?.host == "github.com")
    #expect(token?.service == .gitHub)
    #expect(SignIn.needed(words: authenticationFailed, remoteAddress: "https://gitlab.mycompany.com/a/b.git")
            == SignIn(service: .gitLab, need: .account, host: "gitlab.mycompany.com", usesSSH: false))
    #expect(SignIn.needed(words: permissionDenied, remoteAddress: "git@git.example.com:a/b.git")
            == SignIn(service: .other, need: .account, host: "git.example.com", usesSSH: true))
}

@Test func onlyAPushOrAnUpdateSaysWhyItFailed() throws {
    let box = try Sandbox()
    defer { box.remove() }
    try FileManager.default.createDirectory(at: box.folder("app"), withIntermediateDirectories: true)
    try box.git(["init", "-q", "-b", "main"], in: "app")
    try box.git(["remote", "add", "origin", "https://me:secret@github.com/a/b.git"], in: "app")
    let app = box.folder("app")

    #expect(GitWriter.explain(.failed(authenticationFailed), remote: "origin", in: app, pushing: true)
            == .notSignedIn(SignIn(service: .gitHub, need: .account, host: "github.com", usesSSH: false)))
    // An update reads the address it fetches from, not the one it pushes to.
    #expect(GitWriter.explain(.failed(hostKeyFailed), remote: "origin", in: app, pushing: false)
            == .notSignedIn(SignIn(service: .gitHub, need: .trustServer, host: "github.com", usesSSH: false)))
    #expect(GitWriter.explain(.failed(noHost), remote: "origin", in: app, pushing: true) == .offline)
    #expect(GitWriter.explain(.failed("lint failed"), remote: "origin", in: app, pushing: true) == .failed("lint failed"))
    // Anything that is not a failure is left alone.
    #expect(GitWriter.explain(.done, remote: "origin", in: app, pushing: true) == .done)
    #expect(GitWriter.explain(.serverIsAhead, remote: "origin", in: app, pushing: true) == .serverIsAhead)
}
