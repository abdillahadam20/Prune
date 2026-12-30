import PruneCore
import SwiftUI

/// The last look before the plan runs: every item by name, under what will happen to it.
struct PlanQuestion: View {
    let items: [PlanItem]
    /// With the items as they are now: files the user unticked are no longer part of them.
    let onAction: ([PlanItem], Remover.Way) -> Void
    /// The Trash unless the user says otherwise, because this work exists nowhere else.
    @State private var way = Remover.Way.trash
    @State private var listHeight: CGFloat = 0
    /// Files of the apps to uninstall that stay after all.
    @State private var kept: Set<URL> = []
    /// Files that may belong to the app, and that the user wants gone too.
    @State private var added: Set<URL> = []

    private var worktrees: [PlanItem] { items.filter(\.isWorktree) }
    private var caches: [PlanItem] { items.filter(\.isCache) }
    private var docker: [PlanItem] { items.filter(\.isDocker) }
    private var things: [PlanItem] { items.filter { $0.dockerThing != nil } }
    private func things(_ kind: DockerThing.Kind) -> [PlanItem] { items.filter { $0.dockerThing?.kind == kind } }
    private var uninstalls: [PlanItem] { items.filter(\.isUninstall) }
    private var apps: [PlanItem] { items.filter(\.isApp) }
    private var own: [PlanItem] { items.filter(\.isOwnWork) }
    private var deleted: [PlanItem] { worktrees + caches + docker + things + (way == .permanent ? own : []) }
    private var trashed: [PlanItem] { way == .trash ? own : [] }

    private func asChosen(_ item: PlanItem) -> PlanItem {
        guard case .uninstall(let app) = item.target else { return item }
        let chosen = app.adding(added).keeping(kept)
        return PlanItem(target: .uninstall(chosen), bytes: chosen.bytes)
    }

    private var title: String {
        var steps: [String] = []
        if !deleted.isEmpty { steps.append(tr("delete ", "hapus ") + ByteFormat.gigabytes(deleted.total)) }
        if !trashed.isEmpty { steps.append(tr("move \(ByteFormat.gigabytes(trashed.total)) to the Trash", "pindahkan \(ByteFormat.gigabytes(trashed.total)) ke Trash")) }
        if !apps.isEmpty { steps.append(tr("quit ", "tutup ") + counted(apps.count, "app", "app")) }
        if !uninstalls.isEmpty { steps.append("uninstall " + counted(uninstalls.count, "app", "app")) }
        let text = steps.count > 1 ? steps.dropLast().joined(separator: ", ") + tr(" and ", " dan ") + steps.last! : steps.first ?? ""
        return text.prefix(1).uppercased() + text.dropFirst() + "?"
    }

    private var action: String {
        if !deleted.isEmpty { return tr("Delete now", "Hapus sekarang") }
        if !trashed.isEmpty { return tr("Move to Trash", "Pindahkan ke Trash") }
        return uninstalls.isEmpty ? tr("Quit apps", "Tutup app") : tr("Uninstall now", "Uninstall sekarang")
    }

    var body: some View {
        AskDialog(symbol: items.count > apps.count ? "trash" : "power", title: title, action: action,
                  isDestructive: items.count > apps.count, onAction: { onAction(items.map(asChosen), way) }) {
            // As tall as the list, until it would push the buttons off a small screen.
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // What nothing brings back comes first, where nobody has to scroll for it.
                    group(tr("Docker volumes, picked by you", "Volume Docker, pilihanmu"), things(.volume),
                          tr("A volume can hold a database or uploaded files. Once deleted, nothing brings it back.",
                             "Volume bisa berisi database atau file upload. Setelah dihapus, tidak bisa dikembalikan."), isWarning: true)
                    group(tr("Docker containers, picked by you", "Container Docker, pilihanmu"), things(.container),
                          tr("What was changed inside them is gone for good. Their volumes stay.",
                             "Yang diubah di dalamnya hilang permanen. Volume-nya tetap ada."))
                    group(tr("Docker images, picked by you", "Image Docker, pilihanmu"), things(.image),
                          tr("Deleted for good. Docker downloads them again when needed, but one you built yourself has to be built again.",
                             "Dihapus permanen. Docker mengunduhnya lagi saat butuh, tapi image buatanmu sendiri harus di-build ulang."))
                    if !own.isEmpty {
                        group(tr("Your work, picked by you", "Pekerjaan yang kamu pilih sendiri"), own.filter { !$0.isFile }, ownNote)
                        group(tr("Files and folders you ticked", "File dan folder yang kamu centang"), own.filter(\.isFile),
                              tr("Folders go with everything in them. Files here may exist nowhere else.",
                                 "Folder terhapus beserta seluruh isinya. File di sini bisa jadi tidak ada di tempat lain."))
                        VStack(spacing: 8) {
                            choice(.trash, tr("Move to the Trash", "Pindahkan ke Trash"),
                                   tr("You can put it back. The space is free once you empty the Trash.", "Masih bisa dikembalikan. Ruang disk kembali setelah Trash dikosongkan."))
                            choice(.permanent, tr("Delete for good", "Hapus permanen"),
                                   tr("Frees the space now. It cannot be undone.", "Ruang disk langsung kembali. Tidak bisa dibatalkan."))
                        }
                    }
                    group(tr("Finished tasks", "Pekerjaan selesai"), worktrees,
                          tr("The copy and its branch are deleted for good. They do not go to the Trash.",
                             "Salinan dan branch-nya dihapus permanen, tidak masuk ke Trash."))
                    group(tr("Temporary files", "File sementara"), caches,
                          tr("Deleted for good, not to the Trash. Apps make them again when they need them.",
                             "Dihapus permanen, tidak masuk ke Trash. App membuatnya lagi saat butuh."))
                    group("Docker", docker,
                          tr("Docker deletes this for good. The next build takes longer once.",
                             "Docker menghapusnya permanen. Build berikutnya lebih lama, sekali saja."))
                    group("Uninstall", uninstalls.filter { !$0.isDeletedByHomebrew },
                          tr("The apps and the ticked files move to the Trash, so you can still put them back.",
                             "App dan file yang dicentang dipindah ke Trash, jadi masih bisa dikembalikan."))
                    group(tr("Uninstall with Homebrew", "Uninstall lewat Homebrew"), uninstalls.filter(\.isDeletedByHomebrew),
                          tr("Homebrew deletes these apps for good; you can install them again. The ticked files move to the Trash.",
                             "Homebrew menghapus app ini permanen, tapi bisa dipasang lagi. File yang dicentang dipindah ke Trash."))
                    uninstallNotes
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
            .frame(height: min(listHeight, 460))
            .scrollBounceBehavior(.basedOnSize)
        }
    }

    /// What will happen on screen while the uninstall runs.
    @ViewBuilder private var uninstallNotes: some View {
        let names = { (belongs: (PlanItem) -> Bool) in uninstalls.filter(belongs).map(\.name).joined(separator: ", ") }
        let open = names(\.quitsFirst), locked = names(\.asksPassword)
        if !open.isEmpty {
            note("power", tr("Prune first closes \(open), the normal way. Save your work there. If it does not close, it is not uninstalled.",
                             "Prune menutup \(open) dulu dengan cara biasa. Simpan dulu pekerjaanmu di sana. Kalau tidak mau tertutup, uninstall-nya dilewati."))
        }
        if !locked.isEmpty {
            note("lock", tr("macOS will ask for your Mac's password for \(locked). You type it in macOS's own window, so Prune never sees it. The first time, macOS also asks whether Prune may use Finder.",
                            "macOS akan minta password Mac kamu untuk \(locked). Kamu mengetiknya di jendela macOS, jadi Prune tidak pernah melihatnya. Pertama kali, macOS juga bertanya apakah Prune boleh memakai Finder."))
        }
    }

    private func note(_ symbol: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: symbol).foregroundStyle(Theme.ink).frame(width: 14)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 12.5))
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: 10))
    }

    private var ownNote: String {
        guard own.contains(where: { if case .task = $0.target { true } else { false } }) else {
            return tr("Files here may exist nowhere else.", "File di sini bisa jadi tidak ada di tempat lain.")
        }
        return tr("Branches stay. What is not committed, is on no branch, or is ignored by git, such as .env, may exist only here.",
                  "Branch tetap disimpan. Yang belum di-commit, tidak ada di branch mana pun, atau diabaikan git seperti .env, bisa jadi cuma ada di sini.")
    }

    private func choice(_ value: Remover.Way, _ name: String, _ note: String) -> some View {
        let isChosen = way == value
        return Button { way = value } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: isChosen ? "largecircle.fill.circle" : "circle").font(.system(size: 15))
                    .foregroundStyle(isChosen ? Theme.accent : Theme.faint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).fontWeight(.semibold).foregroundStyle(Theme.ink)
                    Text(note).font(.system(size: 12.5)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(isChosen ? Theme.accent.opacity(0.08) : Theme.paper, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    /// Every file that goes along with the app. An unticked one stays where it is.
    private func leftovers(of app: InstalledApp) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(app.leftovers, id: \.self) { file in
                leftover(file, of: app, isTicked: !kept.contains(file)) { kept.formSymmetricDifference([file]) }
            }
            if !app.possibleLeftovers.isEmpty {
                Text(possibleNote(app)).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                    .fixedSize(horizontal: false, vertical: true).padding(.top, 8).padding(.bottom, 4)
                ForEach(app.possibleLeftovers, id: \.self) { file in
                    leftover(file, of: app, isTicked: added.contains(file)) { added.formSymmetricDifference([file]) }
                }
                .disabled(app.possibleUsedBy != nil)
            }
        }
        .padding(.leading, 2).padding(.top, -3)
    }

    private func possibleNote(_ app: InstalledApp) -> String {
        if let program = app.possibleUsedBy {
            return tr("These may belong to \(app.name) too, but \(program) is running from them, so they stay. To remove them as well, cancel, stop \(program) and scan again.",
                      "Ini mungkin juga milik \(app.name), tapi \(program) sedang berjalan dari sini, jadi tidak ikut dihapus. Kalau mau ikut dihapus, batalkan, hentikan \(program), lalu pindai ulang.")
        }
        return tr("These have the same name and may belong to \(app.name), or to another tool. Tick them only if you no longer need them.",
                  "Namanya sama, jadi mungkin milik \(app.name), mungkin juga milik alat lain. Centang hanya kalau sudah tidak kamu butuhkan.")
    }

    private func leftover(_ file: URL, of app: InstalledApp, isTicked: Bool, toggle: @escaping () -> Void) -> some View {
        let path = NSString(string: file.path).abbreviatingWithTildeInPath
        return Button(action: toggle) {
            HStack(spacing: 9) {
                CheckBox(isOn: isTicked)
                Text(path).foregroundStyle(isTicked ? Theme.ink : Theme.dim).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 6)
                if let size = app.leftoverSizes[file] { Text(ByteFormat.gigabytes(size)).monospacedDigit().fixedSize() }
            }
            .font(.system(size: 12.5))
            .frame(minHeight: 25)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(path)
        .accessibilityAddTraits(isTicked ? .isSelected : [])
    }

    @ViewBuilder private func group(_ heading: String, _ items: [PlanItem], _ note: String, isWarning: Bool = false) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 9) {
                Text(heading).font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
                Rectangle().fill(Theme.line).frame(height: 1)
                ForEach(items) { item in
                    HStack(spacing: 12) {
                        Text(item.name).foregroundStyle(Theme.ink).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(asChosen(item).size).monospacedDigit()
                    }
                    if case .uninstall(let app) = item.target { leftovers(of: app) }
                    if case .task(let task) = item.target {
                        Text(task.reason).font(.system(size: 12.5)).foregroundStyle(Theme.amber).padding(.top, -6)
                    }
                }
                Text(note).font(.system(size: 12.5, weight: isWarning ? .medium : .regular)).foregroundStyle(isWarning ? Theme.amber : Theme.dim)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
