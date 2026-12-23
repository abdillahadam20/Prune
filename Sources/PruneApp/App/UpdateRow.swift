import AppKit
import PruneCore
import SwiftUI

/// The version at the bottom of the sidebar, and the button that looks for a newer one.
struct UpdateRow: View {
    @Environment(AppState.self) private var state
    private var updates: UpdateState { state.updates }

    var body: some View {
        if let version = updates.version {
            VStack(alignment: .leading, spacing: 6) {
                Button { Task { await updates.check() } } label: {
                    HStack(spacing: 7) {
                        if updates.isBusy {
                            ProgressView().controlSize(.mini).frame(width: 14)
                        } else {
                            Image(systemName: symbol).font(.system(size: 12, weight: .medium)).frame(width: 14)
                        }
                        Text(label).lineLimit(1).minimumScaleFactor(0.85)
                        Spacer(minLength: 4)
                        if !isFound { Text(version).foregroundStyle(Theme.dim) }
                    }
                    .font(.system(size: 12.5, weight: isFound ? .semibold : .regular))
                    .foregroundStyle(isFound ? .white : Theme.ink)
                    .padding(.horizontal, isFound ? 11 : 0).frame(height: isFound ? 34 : 20)
                    .background(isFound ? Theme.brand : .clear, in: RoundedRectangle(cornerRadius: 9))
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowStyle(fadesWhenDisabled: false))
                .disabled(updates.isBusy)
                .help(tr("Prune asks GitHub once a day. You can turn that off in the Prune menu.", "Prune bertanya ke GitHub sekali sehari. Bisa dimatikan di menu Prune."))
                if case .failed(let problem) = updates.step {
                    Text(problem.text).font(.system(size: 12)).foregroundStyle(Theme.amber).fixedSize(horizontal: false, vertical: true)
                    if problem != .offline {
                        Button(tr("Open the download page", "Buka halaman unduhan")) { NSWorkspace.shared.open(AppUpdater.releasePage) }
                            .buttonStyle(RowStyle())
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(Theme.brand)
                    }
                }
            }
            .sheet(isPresented: Bindable(updates).isAsking) { question }
        }
    }

    private var isFound: Bool { if case .found = updates.step { true } else { false } }

    private var symbol: String {
        switch updates.step {
        case .newest: "checkmark"
        case .found: "arrow.down.circle.fill"
        default: "arrow.clockwise"
        }
    }

    private var label: String {
        switch updates.step {
        case .idle: tr("Check for updates", "Cek pembaruan")
        case .checking: tr("Checking…", "Mengecek…")
        case .newest: tr("Up to date", "Sudah terbaru")
        case .found(let update): tr("Update to \(update.version)", "Perbarui ke \(update.version)")
        case .installing: tr("Updating…", "Memperbarui…")
        case .failed: tr("Try again", "Coba lagi")
        }
    }

    @ViewBuilder private var question: some View {
        if case .found(let update) = updates.step {
            UpdateQuestion(new: update.version, current: updates.version ?? "") {
                Task { await updates.install { state.isRunningPlan || state.git.running != nil } }
            }
        }
    }
}

struct UpdateQuestion: View {
    let new: String
    let current: String
    let onAction: () -> Void

    var body: some View {
        AskDialog(symbol: "arrow.down", title: tr("Prune \(new) is out", "Prune \(new) sudah ada"), action: tr("Update", "Perbarui"), onAction: onAction) {
            Text(tr("You have \(current). Prune downloads the new version, closes and opens again. Your settings stay.",
                    "Kamu memakai \(current). Prune mengunduh versi baru, menutup, lalu terbuka lagi. Pengaturanmu tetap ada."))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
