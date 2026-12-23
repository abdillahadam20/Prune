import PruneCore
import SwiftUI

struct Sidebar: View {
    @Environment(AppState.self) private var state

    /// People without git projects never see Git.
    private var sections: [Section] {
        Section.allCases.filter { $0 != .git || state.section == .git || !state.gitRepos.isEmpty }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                PruneMark().frame(height: 34)
                Text("Prune").font(.system(size: 20, weight: .bold)).foregroundStyle(Theme.ink)
            }
            .padding(.leading, 14)
            .padding(.top, 58)
            .padding(.bottom, 10)

            VStack(spacing: 6) {
                ForEach(sections) { SidebarRow(section: $0) }
            }
            Spacer()
            if let usage = state.usage {
                Meters(usage: usage).padding(.horizontal, 12)
            }
            UpdateRow().padding(.horizontal, 12).padding(.top, 24)
            FeedbackRow().padding(.horizontal, 12).padding(.top, 14)
            LanguageSwitch().padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 20)
        }
        .padding(.horizontal, 12)
        .frame(maxHeight: .infinity)
        .background(Theme.rail)
    }
}

private struct SidebarRow: View {
    @Environment(AppState.self) private var state
    let section: Section

    private var detail: String? {
        switch section {
        case .work: state.work == nil ? nil : "\(state.openWork.count + state.activeFolders.count)"
        case .clean: state.cleanable.map(ByteFormat.gigabytes)
        case .optimize: state.idleApps.isEmpty ? nil : "\(state.idleApps.count)"
        case .uninstall: state.rareApps.isEmpty ? nil : "\(state.rareApps.count)"
        default: nil
        }
    }

    var body: some View {
        let selected = state.section == section
        Button {
            state.openedWork = nil
            state.openedDiskFolder = nil
            if section == .git, state.git.repo == nil, let first = state.gitRepos.first { state.git.open(repo: first, folder: first) }
            state.section = section
        } label: {
            HStack(spacing: 10) {
                Image(systemName: section.symbol).font(.system(size: 15)).frame(width: 20)
                Text(section.title).font(.system(size: 14.5, weight: selected ? .semibold : .regular))
                Spacer()
                if let detail {
                    Text(detail).font(.system(size: 12.5)).foregroundStyle(Theme.dim)
                }
            }
            .foregroundStyle(selected ? Theme.ink : Theme.dim)
            .padding(.horizontal, 12)
            .frame(height: 34)
            .background(selected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct Meters: View {
    let usage: SystemUsage

    var body: some View {
        VStack(spacing: 20) {
            meter(tr("Memory", "Memori"), "\(ByteFormat.memory(usage.memoryUsed, unit: false)) \(tr("of", "dari")) \(ByteFormat.memory(usage.memoryTotal, digits: 0))", usage.memoryUsed, usage.memoryTotal)
            meter("Swap", usage.swapTotal == 0 ? tr("Not used", "Tidak dipakai") : "\(ByteFormat.memory(usage.swapUsed, unit: false)) \(tr("of", "dari")) \(ByteFormat.memory(usage.swapTotal))", usage.swapUsed, usage.swapTotal)
            meter("Disk", "\(ByteFormat.gigabytes(usage.diskFree)) \(tr("free", "kosong"))", usage.diskTotal - usage.diskFree, usage.diskTotal)
        }
    }

    private func meter(_ label: String, _ value: String, _ used: Int64, _ total: Int64) -> some View {
        let share = total > 0 ? min(max(Double(used) / Double(total), 0), 1) : 0
        return VStack(spacing: 7) {
            HStack {
                Text(label).foregroundStyle(Theme.dim)
                Spacer()
                Text(value).fontWeight(.medium).foregroundStyle(Theme.ink)
            }
            .font(.system(size: 12.5))
            GeometryReader { box in
                Capsule().fill(Theme.track)
                Capsule().fill(share > 0.85 ? Theme.red : Theme.ink).frame(width: box.size.width * share)
            }
            .frame(height: 4)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Two halves of one control, so it is clear that one of them is always on.
struct LanguageSwitch: View {
    @Environment(AppState.self) private var state

    var body: some View {
        HStack(spacing: 2) {
            option(.english, "English")
            option(.indonesian, "Indonesia")
        }
        .padding(3)
        .background(Theme.selected, in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Language", "Bahasa"))
    }

    private func option(_ language: Language, _ name: String) -> some View {
        let selected = state.language == language
        return Button { state.language = language } label: {
            Text(name).font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                .foregroundStyle(selected ? Theme.ink : Theme.dim)
                .frame(maxWidth: .infinity).frame(height: 26)
                .background {
                    if selected {
                        RoundedRectangle(cornerRadius: 6.5).fill(.white).shadow(color: .black.opacity(0.1), radius: 1.5, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
