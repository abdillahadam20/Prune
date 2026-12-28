import PruneCore
import SwiftUI

/// The way in, below the caches. Shown while Docker runs.
struct DockerLink: View {
    @Environment(AppState.self) private var state

    var body: some View {
        if let docker = state.dockerContents {
            let picked = state.dockerThings.filter(state.isPlanned).count
            VStack(alignment: .leading, spacing: 0) {
                GroupHeader(title: "Docker", remark: tr("you choose, nothing is ticked for you", "kamu yang pilih, tidak ada yang dicentang otomatis"))
                Button { state.opensDocker = true } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "shippingbox").font(.system(size: 17)).foregroundStyle(Theme.blue)
                            .frame(width: 32, height: 32).background(Theme.blue.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(tr("Containers, volumes and images", "Container, volume, dan image")).font(.system(size: 15, weight: .medium)).foregroundStyle(Theme.ink)
                            Text([counted(docker.containers.count, "container", "container"), counted(docker.volumes.count, "volume", "volume"), counted(docker.images.count, "image", "image")].joined(separator: ", "))
                                .font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                        }
                        Spacer(minLength: 12)
                        Text(picked == 0 ? tr("Choose what to delete", "Pilih yang mau dihapus") : tr("\(picked) picked", "\(picked) dipilih")).font(.system(size: 13)).foregroundStyle(Theme.dim)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.dim).frame(width: 32)
                    }
                    .padding(.vertical, 10).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                Rectangle().fill(Theme.line).frame(height: 1)
            }
        }
    }
}

/// Everything Docker holds. What nothing uses can be picked, one by one.
struct DockerView: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                BackLink(title: tr("Clean", "Bersihkan")) { state.opensDocker = false }
                VStack(alignment: .leading, spacing: 12) {
                    Text("Docker").font(.system(size: 30, weight: .bold)).foregroundStyle(Theme.ink)
                    Text(tr("Tick what may go. It joins the plan below, and you confirm it there. What is in use cannot be ticked.",
                            "Centang yang boleh dihapus. Pilihanmu masuk ke rencana di bawah, dan kamu konfirmasi lagi di sana. Yang sedang dipakai tidak bisa dicentang."))
                        .font(.system(size: 15)).foregroundStyle(Theme.dim).fixedSize(horizontal: false, vertical: true)
                }
                if let docker = state.dockerContents {
                    lists(docker)
                } else {
                    Text(tr("Docker is not running", "Docker sedang tidak jalan")).foregroundStyle(Theme.dim)
                }
            }
            .padding(.horizontal, layout.gutter).padding(.top, 30).padding(.bottom, 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .disabled(state.isRunningPlan)
        }
        .task { await state.readDocker() }
    }

    @ViewBuilder private func lists(_ docker: DockerContents) -> some View {
        list(tr("Volumes", "Volume"), docker.volumes, "externaldrive",
             note: tr("Where containers keep their data, such as a database. A deleted volume cannot be brought back.",
                      "Tempat container menyimpan data, misalnya database. Volume yang dihapus tidak bisa dikembalikan.")) { entry in
            entry.isInUse ? tr("A container uses it. Delete that container first.", "Dipakai container. Hapus dulu container-nya.")
                : tr("No container uses it, but it may hold your data", "Tidak dipakai container, tapi bisa berisi datamu")
        }
        list(tr("Containers", "Container"), docker.containers, "shippingbox",
             note: tr("One that is running has to be stopped in Docker first. Deleting a container keeps its volumes.",
                      "Yang sedang jalan harus dihentikan dulu di Docker. Menghapus container tidak menghapus volume-nya.")) { $0.detail }
        list(tr("Images", "Image"), docker.images, "square.stack.3d.up",
             note: tr("What containers are made from. Docker downloads an image again when it is needed.",
                      "Bahan untuk membuat container. Docker mengunduhnya lagi saat dibutuhkan.")) { entry in
            [entry.detail, entry.isInUse ? tr("used by a container", "dipakai container")
                : entry.canGo ? tr("goes with Old Docker images on Clean", "ikut Image Docker lama di layar Bersihkan") : tr("not used now", "sedang tidak dipakai")]
                .filter { !$0.isEmpty }.joined(separator: ", ")
        }
        list(tr("Build cache", "Cache build"), docker.builds, "hammer",
             note: tr("Docker cleans this as a whole. Tick Docker build cache on Clean.", "Docker membersihkannya sekaligus. Centang Cache build Docker di layar Bersihkan.")) { entry in
            [entry.detail, entry.isInUse ? tr("in use", "sedang dipakai") : entry.canGo ? tr("can go", "bisa dibersihkan") : tr("shared with an image", "dipakai bersama image")]
                .filter { !$0.isEmpty }.joined(separator: ", ")
        }
    }

    /// The biggest hundred. A build cache can hold thousands.
    private func list(_ title: String, _ entries: [DockerContents.Entry], _ symbol: String, note: String, detail: @escaping (DockerContents.Entry) -> String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            GroupHeader(title: title, remark: "\(counted(entries.count, "item", "item")), \(ByteFormat.gigabytes(entries.reduce(0) { $0 + ($1.bytes ?? 0) }))", note: note,
                        refresh: .init(isRunning: state.isReadingDocker) { Task { await state.readDocker() } })
            if entries.isEmpty { Text(tr("Nothing here", "Kosong")).font(.system(size: 14)).foregroundStyle(Theme.dim).padding(.vertical, 14) }
            LazyVStack(spacing: 0) {
                ForEach(Array(entries.prefix(100).enumerated()), id: \.offset) { _, entry in
                    row(entry, symbol, detail(entry))
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
            }
            if entries.count > 100 {
                Text(tr("and \(entries.count - 100) smaller ones", "dan \(entries.count - 100) lagi yang lebih kecil")).font(.system(size: 13)).foregroundStyle(Theme.dim).padding(.top, 12)
            }
        }
    }

    private func row(_ entry: DockerContents.Entry, _ symbol: String, _ detail: String) -> some View {
        let name = entry.thing?.title ?? (entry.name.isEmpty ? tr("Without a name", "Tanpa nama") : entry.name)
        return HStack(spacing: 4) {
            if let thing = entry.thing { PlanTick(item: state.planItem(thing)) } else { Color.clear.frame(width: 26, height: 1) }
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(entry.thing == nil ? Theme.faint : Theme.blue)
                    .frame(width: 32, height: 32).background((entry.thing == nil ? Theme.faint : Theme.blue).opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 3) {
                    Text(name).font(.system(size: 14.5, weight: .medium)).foregroundStyle(entry.thing == nil ? Theme.dim : Theme.ink)
                    if !detail.isEmpty { Text(detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim) }
                }
                .lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 12)
                Text(entry.bytes.map(ByteFormat.gigabytes) ?? "?").font(.system(size: 14.5)).monospacedDigit().foregroundStyle(Theme.ink)
            }
            .padding(.vertical, 9)
        }
        .help(entry.name)
    }
}
