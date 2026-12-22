import Foundation
import PruneCore

let args = Array(CommandLine.arguments.dropFirst())

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
}

func describe(_ item: WorkItem) -> String {
    let ago = RelativeDateTimeFormatter()
    ago.locale = Locale(identifier: "id_ID")
    var parts: [String] = []
    switch item.state {
    case .main: parts.append("folder utama repo")
    case .merged(let base): parts.append("sudah digabung ke \(base)")
    case .noCommits: parts.append("belum ada commit")
    case .unmerged(let ahead): parts.append(ahead.map { "\($0) commit belum digabung" } ?? "belum digabung")
    case .detached: parts.append("tidak di branch mana pun")
    case .missing: parts.append("foldernya sudah tidak ada")
    }
    if item.uncommittedFiles > 0 { parts.append("\(item.uncommittedFiles) file belum di-commit") }
    if let last = item.lastCommit { parts.append("commit terakhir \(ago.localizedString(for: last, relativeTo: Date()))") }
    return parts.joined(separator: ", ")
}

func printWorktrees(_ rest: [String]) async {
    let showAll = rest.contains("--all")
    let target = rest.first { !$0.hasPrefix("--") }
    let root = target.map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
        ?? FileManager.default.homeDirectoryForCurrentUser
    guard FileManager.default.fileExists(atPath: root.path) else { fail("Folder tidak ditemukan: \(root.path)") }

    let started = Date()
    let scan = await WorkScanner.scan(roots: [root])
    let elapsed = Date().timeIntervalSince(started)
    let items = showAll ? scan.items : scan.items.filter { !$0.worktree.isMain }
    let reposWithWork = Set(items.map(\.repo)).count

    print("\(scan.repos.count) repo di \(root.path), \(items.count) pekerjaan di \(reposWithWork) repo (\(String(format: "%.1f", elapsed)) dtk)")

    let titles: [WorkCategory: String] = [.active: "Sedang dikerjakan", .done: "Selesai, aman dihapus", .needsCheck: "Perlu dicek dulu"]
    for group in WorkCategory.allCases {
        let rows = items.filter { $0.category() == group }
        guard !rows.isEmpty else { continue }
        print("\n\(titles[group]!) (\(rows.count))")
        for item in rows {
            print("  \(item.repo.lastPathComponent)  \(item.worktree.branch ?? "(detached)")")
            print("    \(describe(item))")
            print("    \(item.worktree.path)")
        }
    }
}

switch args.first {
case "worktrees":
    await printWorktrees(Array(args.dropFirst()))
default:
    print("""
    prune: alat terminal untuk mengecek data Prune

      prune worktrees [folder] [--all]
          Cari semua repo git di folder (bawaan: home), lalu tampilkan worktree-nya
          dalam tiga kelompok. --all ikut menampilkan folder utama tiap repo.
    """)
}
