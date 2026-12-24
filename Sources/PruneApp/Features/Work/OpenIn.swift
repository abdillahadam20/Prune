import PruneCore
import AppKit
import SwiftUI

/// Git apps and editors that can take over from Prune.
struct OpenInApp: Identifiable {
    let name: String
    let id: String
    /// For apps that open a project through a link instead of a folder.
    var link: String?

    private static let known = [
        OpenInApp(name: "SourceGit", id: "com.sourcegit-scm.sourcegit"),
        OpenInApp(name: "GitKraken", id: "com.axosoft.gitkraken", link: "gitkraken://repo"),
        OpenInApp(name: "Fork", id: "com.DanPristupov.Fork"),
        OpenInApp(name: "Tower", id: "com.fournova.Tower3"),
        OpenInApp(name: "Sourcetree", id: "com.torusknot.SourceTreeNotMAS"),
        OpenInApp(name: "Sublime Merge", id: "com.sublimemerge"),
        OpenInApp(name: "GitHub Desktop", id: "com.github.GitHubClient", link: "x-github-client://openLocalRepo"),
        OpenInApp(name: "VS Code", id: "com.microsoft.VSCode"),
        OpenInApp(name: "Cursor", id: "com.todesktop.230313mzl4w4u92"),
        OpenInApp(name: "Zed", id: "dev.zed.Zed"),
    ]

    @MainActor static var installed: [OpenInApp] { known.filter { $0.url != nil } }

    @MainActor private var url: URL? { NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) }

    @MainActor func open(_ folder: URL) {
        guard let url else { return }
        if let link, let path = folder.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed), let target = URL(string: link + path) {
            NSWorkspace.shared.open(target)
        } else {
            let configuration = NSWorkspace.OpenConfiguration()
            // Read only by an app that is not running yet; the others take the folder itself.
            configuration.arguments = [folder.path]
            NSWorkspace.shared.open([folder], withApplicationAt: url, configuration: configuration)
        }
    }
}

struct OpenInItems: View {
    let folder: URL

    var body: some View {
        ForEach(OpenInApp.installed) { app in
            Button(tr("Open in ", "Buka di ") + app.name) { app.open(folder) }
        }
    }
}

/// Looks like `ActionButton`. Hidden when no known app is installed.
struct OpenInMenu: View {
    let folder: URL

    var body: some View {
        if !OpenInApp.installed.isEmpty {
            Menu {
                OpenInItems(folder: folder)
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.forward.app").font(.system(size: 12, weight: .semibold))
                    Text(tr("Open in", "Buka di")).font(.system(size: 13.5, weight: .medium))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(Theme.dim)
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 14).frame(height: 38)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 9))
                .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(Theme.line) }
                .contentShape(Rectangle())
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .fixedSize()
            .pointingHand()
        }
    }
}
