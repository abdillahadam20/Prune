import AppKit
import PruneCore
import SwiftUI

/// What to do when git or gh cannot reach a server yet: the steps in words, the commands to copy,
/// and where to read more. Prune never runs these commands itself.
struct SignInGuide: View {
    struct Step: Identifiable {
        let id: Int
        let text: String
        var command: String?
        var link: (title: String, url: URL)?
    }

    let title: String
    let steps: [Step]
    var onRetry: (() -> Void)?
    var onClose: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "person.crop.circle.badge.exclamationmark")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.amber)
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(steps) { step in
                        row(step)
                    }
                }
                buttons
                Text(tr("You sign in with the official tool. Prune never sees your password.",
                        "Kamu login lewat alat resminya. Prune tidak pernah melihat password kamu."))
                    .font(.system(size: 12)).foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .topTrailing) {
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.dim).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .accessibilityLabel(tr("Close", "Tutup"))
                .padding(10)
            }
        }
    }

    private func row(_ step: Step) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(step.id)").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.dim)
            VStack(alignment: .leading, spacing: 6) {
                Text(step.text).font(.system(size: 13)).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let command = step.command {
                    CommandBox(command: command)
                }
                if let link = step.link {
                    Button(link.title) { NSWorkspace.shared.open(link.url) }
                        .buttonStyle(QuietButtonStyle())
                }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        let hasCommand = steps.contains { $0.command != nil }
        HStack(spacing: 8) {
            if hasCommand {
                Button(tr("Open Terminal", "Buka Terminal")) { openTerminal() }
                    .buttonStyle(QuietButtonStyle(isTinted: true))
            }
            if let onRetry {
                Button(tr("Try again", "Coba lagi"), action: onRetry)
                    .buttonStyle(QuietButtonStyle())
            }
        }
    }

    private func openTerminal() {
        guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
        NSWorkspace.shared.openApplication(at: terminal, configuration: NSWorkspace.OpenConfiguration()) { _, _ in }
    }

    // MARK: Steps

    /// The same steps for the Work screen and the Git screen. Without a sign-in to explain, GitHub over HTTPS is assumed.
    static func steps(service: SignIn.Service = .gitHub, host: String = "github.com", usesSSH: Bool = false,
                      need: SignIn.Need = .account, forPullRequests: Bool = false) -> [Step] {
        // A host that is not plain is not put into a command, and its service is unknown.
        let isPlain = !host.isEmpty && host.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "." || $0 == "-") }
        let service = isPlain ? service : .other
        let name = isPlain ? host : ""
        let byHost = name == "github.com" ? "" : " --hostname " + name
        var steps = Builder()
        // A Mac that does not know the server only needs to be introduced to it.
        if need == .trustServer {
            steps.add(tr("Connect once and type yes, if you trust this server.", "Hubungkan sekali lalu ketik yes, kalau kamu percaya server ini."),
                      command: isPlain ? "ssh -T git@" + name : nil)
            return steps.list
        }
        switch service {
        case .gitHub:
            if !PullRequestScanner.isInstalled {
                steps.add(tr("Install GitHub's gh tool.", "Pasang alat gh dari GitHub."), install: "gh", get: (tr("Get gh", "Ambil gh"), "https://cli.github.com"))
            }
            if usesSSH {
                steps.add(tr("Sign in, and let gh add an SSH key.", "Login, lalu biarkan gh menambahkan SSH key."),
                          command: "gh auth login --git-protocol ssh" + byHost)
            } else {
                steps.add(tr("Sign in. Your browser opens.", "Login. Browser kamu akan terbuka."), command: "gh auth login" + byHost)
                // A pull request list needs gh alone; a push needs git to use the same sign-in.
                if !forPullRequests {
                    steps.add(tr("Let git use that sign-in.", "Izinkan git memakai login itu."), command: "gh auth setup-git" + byHost)
                }
            }
        case .gitLab:
            if usesSSH {
                steps.add(tr("Add your SSH key to GitLab.", "Tambahkan SSH key kamu ke GitLab."),
                          link: (tr("How to do it", "Lihat caranya"), "https://docs.gitlab.com/user/ssh/"))
            } else {
                if !isInstalled("glab") {
                    steps.add(tr("Install GitLab's glab tool.", "Pasang alat glab dari GitLab."), install: "glab", get: (tr("Get glab", "Ambil glab"), "https://docs.gitlab.com/cli/"))
                }
                steps.add(tr("Sign in. Your browser opens.", "Login. Browser kamu akan terbuka."),
                          command: "glab auth login --hostname " + name + " --web --setup-git-credential-helper")
            }
        case .other:
            steps.add(tr("Push once from Terminal, inside the project folder, so that git can ask for your sign-in.",
                         "Push sekali dari Terminal, di dalam folder proyeknya, supaya git bisa meminta login kamu."), command: "git push")
        }
        return steps.list
    }

    private struct Builder {
        private var steps: [Step] = []

        mutating func add(_ text: String, command: String? = nil, link: (String, String)? = nil) {
            let id = steps.count + 1
            let target = link.flatMap { pair in URL(string: pair.1).map { (title: pair.0, url: $0) } }
            steps.append(Step(id: id, text: text, command: command, link: target))
        }

        /// Homebrew when it is there, otherwise where to read about the tool.
        mutating func add(_ text: String, install tool: String, get: (String, String)) {
            if Self.hasBrew {
                add(text, command: "brew install " + tool)
            } else {
                add(text, link: get)
            }
        }

        var list: [Step] { steps }

        private static var hasBrew: Bool {
            ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].contains(where: FileManager.default.isExecutableFile)
        }
    }

    /// The same three folders gh is looked for in.
    private static func isInstalled(_ tool: String) -> Bool {
        ["/opt/homebrew/bin/", "/usr/local/bin/", "/opt/local/bin/"].contains { FileManager.default.isExecutableFile(atPath: $0 + tool) }
    }
}

/// A command to copy by hand, because Prune does not run it.
private struct CommandBox: View {
    let command: String
    @State private var isCopied = false

    var body: some View {
        HStack(spacing: 8) {
            Text(command)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(Theme.ink)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { copy() } label: {
                Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isCopied ? Theme.green : Theme.dim)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RowStyle())
            .help(tr("Copy command", "Salin perintah"))
            .accessibilityLabel(tr("Copy command", "Salin perintah"))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 7))
        .overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(Theme.line, lineWidth: 1) }
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(command, forType: .string)
        isCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            isCopied = false
        }
    }
}
