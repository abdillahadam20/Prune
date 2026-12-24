import PruneCore
import SwiftUI

/// The project's branches at the left of the history, by how far along they are.
struct BranchLines: View {
    @Environment(AppState.self) private var state
    let lines: [BranchLine]
    /// Nil when all branches are shown together.
    let chosen: BranchLine?
    @Environment(\.layout) private var layout
    @State private var opened: Set<Group> = []

    private var git: GitState { state.git }
    private static let atFirst = 6

    enum Group: CaseIterable {
        case working, main, joined

        var title: String {
            switch self {
            case .working: tr("In progress", "Sedang dikerjakan")
            case .main: tr("Main version", "Versi utama")
            case .joined: tr("Nothing left to merge", "Sudah masuk semua")
            }
        }
    }

    var body: some View {
        let groups = Dictionary(grouping: lines, by: state.group)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 3) {
                everything
                ForEach(Group.allCases, id: \.self) { group in
                    if let members = groups[group] { section(group, sorted(members)) }
                }
            }
            .padding(.bottom, 32)
        }
        .scrollIndicators(.never)
    }

    private var everything: some View {
        Button { git.show(.all) } label: {
            HStack(spacing: 10) {
                Image(systemName: "square.stack.3d.up").font(.system(size: 13, weight: .medium)).foregroundStyle(Theme.dim).frame(width: 14)
                Text(tr("All branches", "Semua branch")).font(.system(size: 14, weight: .semibold)).foregroundStyle(Theme.ink)
                Spacer(minLength: 6)
                Text("\(lines.count)").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.dim)
            }
            .lineLimit(1)
            .padding(.horizontal, 12).frame(height: 40)
            .background(chosen == nil ? Theme.selected.opacity(0.75) : Theme.rail, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .accessibilityAddTraits(chosen == nil ? .isSelected : [])
    }

    @ViewBuilder private func section(_ group: Group, _ members: [BranchLine]) -> some View {
        Text(group.title).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.dim)
            .lineLimit(1).padding(.horizontal, 12).padding(.top, 15).padding(.bottom, 3)
        ForEach(opened.contains(group) ? members : Array(members.prefix(Self.atFirst))) { line in row(line) }
        if members.count > Self.atFirst, !opened.contains(group) {
            Button(tr("\(members.count - Self.atFirst) more", "\(members.count - Self.atFirst) lagi")) { opened.insert(group) }
                .buttonStyle(RowStyle()).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Theme.accent)
                .padding(.horizontal, 12).frame(height: 30)
        }
    }

    private func row(_ line: BranchLine) -> some View {
        let color = state.color(of: line), isChosen = line.id == chosen?.id
        return Button { git.show(.branch(line.id)) } label: {
            HStack(spacing: 10) {
                Circle().fill(color).frame(width: 10, height: 10).frame(width: 14)
                VStack(alignment: .leading, spacing: 1) {
                    Text(line.id).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Theme.ink)
                        .lineLimit(2).truncationMode(.middle).multilineTextAlignment(.leading)
                    Text(remark(line)).font(.system(size: 12)).foregroundStyle(Theme.dim)
                }
                Spacer(minLength: 6)
                if line.ahead > 0, !line.isMain { Text("\(line.ahead)").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(color).monospacedDigit() }
            }
            .lineLimit(1)
            .padding(.horizontal, 12).padding(.vertical, 6).frame(minHeight: 50)
            .background(isChosen ? color.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
        }
        .buttonStyle(RowStyle())
        .help(line.id)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func remark(_ line: BranchLine) -> String {
        let time = ago(line.branch.date)
        if line.id == git.copy?.branch { return layout.isCompact ? tr("you are here", "kamu di sini") : tr("you are here, ", "kamu di sini, ") + time }
        return line.branch.remote == nil ? time : tr("on the server, ", "di server, ") + time
    }

    private func sorted(_ members: [BranchLine]) -> [BranchLine] {
        members.filter { $0.id == git.copy?.branch } + members.filter { $0.id != git.copy?.branch }
    }
}

/// Where a branch belongs, and the colour it has everywhere in the history.
extension AppState {
    func group(of line: BranchLine) -> BranchLines.Group {
        if line.isMain { return .main }
        // The branch you are on is what you work on, also before its first commit.
        return line.id == git.copy?.branch || (line.ahead > 0 && !wasMerged(line)) ? .working : .joined
    }

    /// A squash merge leaves the branch's own commits outside main, which the scan of the work folders sees through.
    private func wasMerged(_ line: BranchLine) -> Bool {
        (work?.items ?? []).contains { item in
            guard item.repo == git.repo, item.worktree.branch == line.id, case .merged = item.state else { return false }
            return true
        }
    }

    func color(of line: BranchLine) -> Color {
        switch group(of: line) {
        case .main: Theme.green
        case .joined: Theme.violet
        case .working: line.id == git.copy?.branch ? Theme.blue : Theme.amber
        }
    }
}
