import Foundation

/// What someone needs to do before git may talk to a server.
public struct SignIn: Equatable, Sendable {
    public enum Service: Equatable, Sendable { case gitHub, gitLab, other }
    public enum Need: Equatable, Sendable { case account, trustServer }
    public var service: Service
    public var need: Need
    /// "github.com"
    public var host: String
    public var usesSSH: Bool

    /// The words git used for a failure of a push or an update, and the address it was talking to.
    /// Nil when the words are about something else.
    static func needed(words: String, remoteAddress: String) -> SignIn? {
        let need: Need
        if words.contains("Host key verification failed") {
            need = .trustServer
        } else if ["could not read Username", "could not read Password", "Authentication failed for", "Permission denied (publickey"]
            .contains(where: words.contains) {
            need = .account
        } else {
            return nil
        }
        // Without a host there is nothing to tell the user to connect to.
        guard let address = RemoteAddress(remote: remoteAddress), !address.host.isEmpty else { return nil }
        let service: Service = if address.host.contains("github") {
            .gitHub
        } else if address.host.contains("gitlab") {
            .gitLab
        } else {
            .other
        }
        return SignIn(service: service, need: need, host: address.host, usesSSH: address.usesSSH)
    }
}
