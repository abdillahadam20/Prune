import AppKit
import PruneCore
import SwiftUI

struct FeedbackRow: View {
    @Environment(AppState.self) private var state
    /// Kept here, so closing the dialog by accident loses nothing.
    @State private var note = FeedbackNote()

    var body: some View {
        Button { state.isGivingFeedback = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "bubble.left.fill").font(.system(size: 12.5))
                Text(tr("Send feedback", "Kirim masukan"))
            }
            .font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.brand)
            .frame(maxWidth: .infinity).frame(height: 38)
            .background(Theme.brand.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .sheet(isPresented: Bindable(state).isGivingFeedback) { FeedbackDialog(note: $note) }
    }
}

struct FeedbackDialog: View {
    enum Step: Equatable { case writing, sending, sent, failed(FeedbackSender.Problem) }

    @Environment(AppState.self) private var state
    @Binding var note: FeedbackNote
    @State var step = Step.writing

    var body: some View {
        if step == .sent {
            AskDialog(symbol: "checkmark", title: tr("Thank you", "Terima kasih"), action: tr("Done", "Selesai"), hasCancel: false, onAction: {}) {
                Text(tr("Your note has arrived.", "Masukanmu sudah masuk."))
            }
        } else {
            AskDialog(symbol: "bubble.left", title: tr("What should be better?", "Apa yang perlu diperbaiki?"),
                      action: step == .sending ? tr("Sending…", "Mengirim…") : tr("Send", "Kirim"),
                      isReady: note.isReady && step != .sending, staysOpen: true, onAction: send) { form }
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                ForEach(FeedbackNote.Kind.allCases, id: \.self) { kind in
                    let selected = note.kind == kind
                    Button { note.kind = kind } label: {
                        Text(name(kind)).font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                            .foregroundStyle(selected ? .white : Theme.ink)
                            .frame(maxWidth: .infinity).frame(height: 32)
                            .background(selected ? Theme.brand : Theme.selected, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(RowStyle())
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            field(tr("Tell us more", "Ceritakan"), text: $note.text, lines: 5...9)
            stars
            field(tr("Email, if you want a reply", "Email, kalau mau dibalas"), text: $note.email)
            if case .failed(let problem) = step { failure(problem) }
            Text(tr("Goes to a Google Form that only the people who make Prune can read, together with: \(extras). Leave out passwords and private file names.",
                    "Masuk ke Google Form yang hanya bisa dibaca pembuat Prune, bersama: \(extras). Jangan tulis kata sandi atau nama file pribadi."))
                .font(.system(size: 12)).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 6)
        .disabled(step == .sending)
    }

    private var stars: some View {
        HStack(spacing: 2) {
            Text(tr("Your rating (optional)", "Nilai kamu (boleh kosong)")).foregroundStyle(Theme.ink)
            Spacer(minLength: 8)
            ForEach(1...5, id: \.self) { star in
                let filled = star <= note.stars ?? 0
                // A second click on the same star takes the rating back.
                Button { note.stars = note.stars == star ? nil : star } label: {
                    Image(systemName: filled ? "star.fill" : "star").font(.system(size: 17))
                        .foregroundStyle(filled ? Theme.brand : Theme.faint)
                        .frame(width: 28, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(RowStyle())
                .accessibilityLabel(counted(star, "star", "bintang"))
                .accessibilityAddTraits(note.stars == star ? .isSelected : [])
            }
        }
        .font(.system(size: 13))
    }

    private var extras: String { state.updates.version.map { "Mac, Prune \($0)" } ?? "Mac" }

    private func failure(_ problem: FeedbackSender.Problem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(problem == .offline
                ? tr("Not sent: no connection. Your text is still here.", "Belum terkirim: tidak ada koneksi. Tulisanmu masih ada.")
                : tr("Not sent: the form did not accept it. Your text is still here.", "Belum terkirim: formulirnya menolak. Tulisanmu masih ada."))
                .foregroundStyle(Theme.amber).fixedSize(horizontal: false, vertical: true)
            Button(tr("Send it on the website instead", "Kirim lewat website saja")) { openPage() }
                .buttonStyle(RowStyle()).fontWeight(.medium).foregroundStyle(Theme.brand)
        }
        .font(.system(size: 12.5))
    }

    private func name(_ kind: FeedbackNote.Kind) -> String {
        switch kind {
        case .broken: tr("Broken", "Ada yang rusak")
        case .idea: tr("An idea", "Ide")
        case .other: tr("Other", "Lainnya")
        }
    }

    private func send() {
        guard note.isReady, step != .sending else { return }
        step = .sending
        Task {
            do throws(FeedbackSender.Problem) {
                try await FeedbackSender.send(note, version: state.updates.version)
                note = FeedbackNote()
                step = .sent
            } catch { step = .failed(error) }
        }
    }

    private func openPage() {
        var page = URLComponents(string: "https://getprune.web.id" + (state.language == .indonesian ? "/id/feedback" : "/feedback"))!
        page.queryItems = [URLQueryItem(name: "system", value: "Mac")] + (state.updates.version.map { [URLQueryItem(name: "version", value: $0)] } ?? [])
        NSWorkspace.shared.open(page.url!)
    }

    private func field(_ prompt: String, text: Binding<String>, lines: ClosedRange<Int> = 1...1) -> some View {
        TextField("", text: text, axis: lines.upperBound > 1 ? .vertical : .horizontal)
            .lineLimit(lines)
            .textFieldStyle(.plain).font(.system(size: 13.5)).foregroundStyle(Theme.ink)
            .accessibilityLabel(prompt)
            // macOS draws its own hint as dark as typed text.
            .background(alignment: .topLeading) {
                if text.wrappedValue.isEmpty { Text(prompt).font(.system(size: 13.5)).foregroundStyle(Theme.faint).allowsHitTesting(false) }
            }
            .padding(.horizontal, 11).padding(.vertical, 9)
            .background(.white, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Theme.line) }
    }
}
