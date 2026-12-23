import PruneCore
import SwiftUI

/// The last look before the plan runs: every item by name, under what will happen to it.
struct PlanQuestion: View {
    let items: [PlanItem]
    let title: String
    let action: String
    let onAction: () -> Void
    @State private var listHeight: CGFloat = 0

    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter(\.isCache) }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var apps: [PlanItem] { items.filter(\.isApp) }
    private var deletes: Bool { items.contains(where: \.startsTicked) }

    var body: some View {
        AskDialog(symbol: deletes || !uninstalls.isEmpty ? "trash" : "power", title: title, action: action,
                  isDestructive: deletes || !uninstalls.isEmpty, onAction: onAction) {
            // As tall as the list, until it would push the buttons off a small screen.
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    group(tr("Finished tasks", "Pekerjaan selesai"), worktrees,
                          tr("The copy and its branch are deleted for good. They do not go to the Trash.",
                             "Salinan dan branch-nya dihapus permanen, tidak masuk ke Trash."))
                    group(tr("Temporary files", "File sementara"), caches,
                          tr("Deleted for good, not to the Trash. Apps make them again when they need them.",
                             "Dihapus permanen, tidak masuk ke Trash. App membuatnya lagi saat butuh."))
                    group("Uninstall", uninstalls,
                          tr("The apps, their settings and saved data move to the Trash, so you can still put them back.",
                             "App, pengaturan, dan data tersimpannya dipindah ke Trash, jadi masih bisa dikembalikan."))
                    group(tr("Apps to quit", "App yang ditutup"), apps,
                          tr("They quit the normal way. An app may ask you to save first.",
                             "Ditutup dengan cara biasa. App bisa meminta kamu menyimpan dulu."))
                }
                .padding(.top, 6)
                .background(GeometryReader { list in
                    Color.clear.onAppear { listHeight = list.size.height }
                        .onChange(of: list.size.height) { _, height in listHeight = height }
                })
            }
            .frame(height: min(listHeight, 320))
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    @ViewBuilder private func group(_ heading: String, _ items: [PlanItem], _ note: String) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                Text(heading).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
                Rectangle().fill(Theme.line).frame(height: 1)
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        Text(item.name).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(item.size).monospacedDigit()
                    }
                }
                Text(note).font(.system(size: 12.5)).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
