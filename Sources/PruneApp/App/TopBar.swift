import PruneCore
import SwiftUI

/// The window's top bar: the logo, the section notch, the meters and the two controls at the right.
struct TopBar: View {
    @Environment(AppState.self) private var state
    @Environment(\.layout) private var layout
    @Environment(\.colorScheme) private var scheme
    @State private var note = FeedbackNote()
    @State private var showsSettings = false
    /// Held until the settings have closed, because macOS drops a dialog shown while a popover is closing.
    @State private var showsUpdate = false
    @State private var wantsNews = false
    @State private var showsNews = false
    @State private var notchWidth: CGFloat = 480

    private var updates: UpdateState { state.updates }

    private var sections: [Section] {
        Section.allCases.filter { $0 != .git || state.section == .git || !state.gitRepos.isEmpty }
    }

    var body: some View {
        GeometryReader { box in
            ZStack(alignment: .top) {
                Theme.solid
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)
                    .sheet(isPresented: $showsUpdate, onDismiss: { updates.isAsking = false }) { updateQuestion }

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    Rectangle().fill(Theme.line).frame(height: 1)
                }
                .allowsHitTesting(false)

                HStack(spacing: 0) {
                    brand
                    Spacer(minLength: 0)
                    // The meters step aside when the window is too narrow for them and the notch.
                    ViewThatFits(in: .horizontal) {
                        rightGroup(showMeters: true)
                        rightGroup(showMeters: false)
                        rightGroup(showMeters: false, isShort: true)
                    }
                    .frame(width: maxRightWidth(for: box.size.width), alignment: .trailing)
                }
                .padding(.trailing, 24)
                .frame(maxHeight: .infinity)

                notch
            }
            .frame(width: box.size.width, height: 60)
            .background(TitleBar())
            .sheet(isPresented: Bindable(state).isGivingFeedback) { FeedbackDialog(note: $note) }
            .sheet(isPresented: $showsNews) { NewsDialog() }
            .sheet(isPresented: Bindable(updates).showsNews) { UpdatedDialog() }
            .onChange(of: updates.isAsking) { _, isAsking in
                if isAsking, showsSettings { showsSettings = false } else { showsUpdate = isAsking }
            }
            // Why it failed is written in the settings.
            .onChange(of: updates.step) { old, new in
                if case .installing = old, case .failed = new { showsSettings = true }
            }
            .onChange(of: showsSettings) { _, isOpen in
                guard !isOpen else { return }
                if wantsNews {
                    wantsNews = false
                    Task { @MainActor in showsNews = true }
                    return
                }
                guard updates.isAsking else { return }
                Task { @MainActor in showsUpdate = true }
            }
            .onPreferenceChange(NotchWidthKey.self) { width in
                if width > 0 { notchWidth = width }
            }
        }
        .frame(height: 60)
        // The lights hang a little over the screen below.
        .zIndex(1)
    }

    private var brand: some View {
        HStack(spacing: 8) {
            PruneMark(isTree: state.season == .christmas).frame(height: 26)
            Text("Prune").font(.system(size: 16, weight: .bold)).foregroundStyle(Theme.ink)
            // A narrow window has no room for it beside the notch.
            if let season = state.season, !layout.isCompact {
                Text(season == .christmas ? tr("Merry Christmas", "Selamat Natal") : tr("Happy New Year", "Selamat Tahun Baru"))
                    .font(.system(size: 13, weight: .medium)).foregroundStyle(season == .christmas ? Theme.red : Theme.amber)
                    .lineLimit(1).padding(.leading, 6)
            }
        }
        .padding(.leading, 88)
        .allowsHitTesting(false)
    }

    private var notch: some View {
        HStack(spacing: 2) {
            ForEach(sections) { section in
                NotchButton(section: section)
            }
        }
        .padding(.horizontal, 38)
        .frame(height: 48)
        .background {
            NotchShape().fill(Theme.notch).overlay { if scheme == .dark { NotchShape().stroke(Theme.notchEdge, lineWidth: 2).clipShape(NotchShape()) } }.allowsHitTesting(false)
        }
        .overlay(alignment: .top) { if let season = state.season { NotchLights(season: season) } }
        .background(GeometryReader { box in
            Color.clear.preference(key: NotchWidthKey.self, value: box.size.width)
        })
        .animation(.easeInOut(duration: 0.2), value: state.section)
        .tourStop(.menu)
    }

    private func maxRightWidth(for windowWidth: CGFloat) -> CGFloat {
        max(windowWidth / 2 - 24 - notchWidth / 2 - 8, 0)
    }

    private func rightGroup(showMeters: Bool, isShort: Bool = false) -> some View {
        HStack(spacing: 18) {
            if showMeters, state.section != .overview, let usage = state.usage {
                TopMeter(label: tr("Memory", "Memori"), value: ByteFormat.memory(usage.memoryUsed),
                         share: share(usage.memoryUsed, usage.memoryTotal), width: layout.isCompact ? 95 : 110)
                TopMeter(label: "Disk", value: ByteFormat.gigabytes(usage.diskFree),
                         share: share(usage.diskTotal - usage.diskFree, usage.diskTotal), width: layout.isCompact ? 80 : 110)
            }
            HStack(spacing: 8) {
                updateButton
                feedbackButton(isShort: isShort)
            }
            settingsButton
        }
    }

    private func share(_ part: Int64, _ total: Int64) -> Double {
        guard total > 0 else { return 0 }
        return min(max(Double(part) / Double(total), 0), 1)
    }

    /// Only there when a newer Prune is, so nobody has to look for it in the settings.
    @ViewBuilder private var updateButton: some View {
        switch updates.step {
        case .found(let update): updateButton(tr("Update to \(update.version)", "Perbarui ke \(update.version)"))
        case .installing: updateButton(tr("Updating…", "Memperbarui…"))
        default:
            if updates.showsMark, let version = updates.version {
                Button { updates.showsMark = false; showsNews = true } label: {
                    Label(tr("Updated to \(version)", "Diperbarui ke \(version)"), systemImage: "checkmark").lineLimit(1)
                }
                .buttonStyle(QuietButtonStyle())
                .fixedSize()
            }
        }
    }

    private func updateButton(_ label: String) -> some View {
        Button { Task { await updates.check() } } label: {
            HStack(spacing: 6) {
                if updates.isBusy {
                    ProgressView().controlSize(.mini).tint(.white).environment(\.colorScheme, .dark)
                } else {
                    Image(systemName: "arrow.down.circle.fill")
                }
                Text(label).lineLimit(1)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(Theme.brand, in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle(fadesWhenDisabled: false))
        .disabled(updates.isBusy)
        .fixedSize()
    }

    private func feedbackButton(isShort: Bool) -> some View {
        Button { state.isGivingFeedback = true } label: {
            HStack(spacing: 6) {
                Image(systemName: "bubble.left.fill")
                if !isShort { Text(tr("Feedback", "Masukan")).lineLimit(1).fixedSize() }
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.accent)
            .padding(.horizontal, 11)
            .frame(height: 32)
            .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(tr("Send feedback to the people who make Prune.", "Kirim masukan ke pembuat Prune."))
        .accessibilityLabel(tr("Feedback", "Masukan"))
    }

    private var settingsButton: some View {
        Button { showsSettings.toggle() } label: {
            Image(systemName: "gearshape")
                .font(.system(size: 16))
                .foregroundStyle(Theme.ink)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .tourStop(.settings)
        .help(tr("Settings", "Pengaturan"))
        .accessibilityLabel(tr("Settings", "Pengaturan"))
        .popover(isPresented: $showsSettings, arrowEdge: .bottom) { SettingsPanel(onNews: { wantsNews = true; showsSettings = false }, onTour: { showsSettings = false; state.showTour(.menu) }) }
    }

    @ViewBuilder private var updateQuestion: some View {
        if case .found(let update) = updates.step {
            UpdateQuestion(new: update.version, current: updates.version ?? "") {
                Task { await updates.install(state) }
            }
        }
    }
}

private struct NotchButton: View {
    @Environment(AppState.self) private var state
    let section: Section
    @State private var isHovered = false

    var body: some View {
        let selected = state.section == section
        Button { state.go(to: section) } label: {
            HStack(spacing: 6) {
                Image(systemName: section.symbol).font(.system(size: 15))
                if selected {
                    Text(section.title).font(.system(size: 13.5, weight: .semibold)).lineLimit(1)
                }
            }
            .foregroundStyle(selected || isHovered ? .white : Theme.notchIcon)
            .frame(width: selected ? nil : 42, height: 32)
            .padding(.horizontal, selected ? 15 : 0)
            .background(selected ? Theme.notchGreen : Color.clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(RowStyle())
        .onHover { isHovered = $0 }
        .help(section.title)
        .accessibilityLabel(section.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A notch hanging from the top edge: flared ends above, rounded bottom corners.
struct NotchShape: Shape {
    func path(in rect: CGRect) -> Path {
        let flare: CGFloat = 15
        let radius: CGFloat = 19
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - flare, y: rect.minY + flare),
                          control: CGPoint(x: rect.maxX - flare, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - flare, y: rect.maxY - radius))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - flare - radius, y: rect.maxY),
                          control: CGPoint(x: rect.maxX - flare, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + flare + radius, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.minX + flare, y: rect.maxY - radius),
                          control: CGPoint(x: rect.minX + flare, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + flare, y: rect.minY + flare))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY),
                          control: CGPoint(x: rect.minX + flare, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

private struct TopMeter: View {
    let label: String
    let value: String
    let share: Double
    let width: CGFloat

    var body: some View {
        VStack(spacing: 5) {
            HStack(spacing: 4) {
                Text(label).foregroundStyle(Theme.dim).lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                Text(value).fontWeight(.semibold).foregroundStyle(Theme.ink)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            .font(.system(size: 12))
            GeometryReader { box in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.track)
                    Capsule().fill(share > 0.85 ? Theme.red : Theme.ink)
                        .frame(width: box.size.width * share)
                }
            }
            .frame(height: 4)
        }
        .frame(width: width)
        .accessibilityElement(children: .combine)
    }
}

private struct NotchWidthKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
