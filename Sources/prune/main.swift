import Foundation
import PruneCore

// The terminal tool speaks Indonesian only, numbers included.
Language.current = .indonesian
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
    case .main:
        parts.append("folder utama repo")
        if let base = item.branchToReturnTo { parts.append("branch-nya sudah digabung, bisa pindah ke \(base)") }
    case .merged(let base): parts.append("sudah digabung ke \(base)")
    case .noCommits: parts.append("belum ada commit")
    case .unmerged(let ahead): parts.append(ahead.map { "\($0) commit belum digabung" } ?? "belum digabung")
    case .detached:
        switch item.holder {
        case .main(let base): parts.append("tanpa branch, commit-nya sudah ada di \(base)")
        case .branch(let name): parts.append("tanpa branch, commit-nya ada di \(name)")
        case nil: parts.append("tidak di branch mana pun")
        }
    case .missing: parts.append("foldernya sudah tidak ada")
    }
    switch item.uncommittedFiles {
    case nil: parts.append("perubahan tidak bisa dibaca")
    case let count? where count > 0: parts.append("\(count) file belum di-commit")
    default: break
    }
    if let files = item.localOnlyFiles, !files.isEmpty {
        parts.append("file lokal: \(files.prefix(3).joined(separator: ", "))" + (files.count > 3 ? " dan \(files.count - 3) lagi" : ""))
    }
    if item.worktree.isLocked { parts.append("dikunci") }
    if let program = item.runningProgram { parts.append("dipakai \(program)") }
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

func printInstalled() async {
    for app in await InstalledAppScanner.scan() {
        let sign = app.lastSign.map { "\($0.formatted(.iso8601.year().month().day())) \(app.evidence!)" } ?? "tanpa catatan"
        print("\(app.isRare() ? "jarang " : "       ")\(ByteFormat.gigabytes(app.appBytes)) + \(ByteFormat.gigabytes(app.leftoverBytes))  \(app.name)  [\(sign)]"
            + (app.isRunning ? "  terbuka" : "") + (app.asksPassword ? "  butuh password" : "") + (app.blocker.map { "  \($0)" } ?? ""))
        for file in app.leftovers { print("         \(file.path)") }
        for file in app.possibleLeftovers { print("       ? \(file.path)" + (app.possibleUsedBy.map { "  dipakai \($0)" } ?? "")) }
    }
}

func printFolders(_ rest: [String]) async {
    if let path = rest.first {
        let chosen = await FolderScanner.scan(chosen: URL(fileURLWithPath: (path as NSString).expandingTildeInPath))
        guard chosen.isReachable else { fail("Folder tidak ditemukan: \(path)") }
        for item in chosen.repos { print("git     \(item.worktree.path)  \(describe(item))") }
        for folder in chosen.folders { print("folder  \(folder.url.path)\(folder.isLoose ? " (file lepas)" : "")  \(ByteFormat.gigabytes(folder.bytes)), terakhir \(ago(folder.latest.changedAt))") }
        return
    }
    let repos = RepoFinder.repos(under: FileManager.default.homeDirectoryForCurrentUser)
    let started = Date()
    let folders = await FolderScanner.scan(repos: repos)
    print("\(folders.count) folder non-git berubah 30 hari terakhir (\(String(format: "%.1f", Date().timeIntervalSince(started))) dtk)\n")
    for folder in folders {
        print("\(ByteFormat.gigabytes(folder.bytes))  \(folder.url.path)\(folder.isLoose ? " (file lepas)" : "")  \(folder.files.count) file, terakhir \(ago(folder.latest.changedAt))")
    }
}

func printMap() async {
    let started = Date()
    let folders = await DiskMapScanner.scan()
    print("\(ByteFormat.gigabytes(folders.reduce(0) { $0 + $1.bytes })) di \(folders.count) folder tersembunyi (\(String(format: "%.1f", Date().timeIntervalSince(started))) dtk)\n")
    for folder in folders { print("\(ByteFormat.gigabytes(folder.bytes))  ~/\(folder.path)  \(folder.kind)") }
}

func printApps() {
    for app in AppScanner.openApps() {
        print("\(ByteFormat.appMemory(app.memory))  (\(ByteFormat.appMemory(app.inMemory)) di memori)  \(app.name)" + (app.program.map { "  (menjalankan \($0))" } ?? ""))
    }
}

func printStorage() async {
    let work = await WorkScanner.scan(roots: [FileManager.default.homeDirectoryForCurrentUser])
    let started = Date()
    let storage = await StorageScanner.scan(work)
    print("Diukur dalam \(String(format: "%.1f", Date().timeIntervalSince(started))) dtk\n")
    print("Proyek         \(ByteFormat.gigabytes(storage.projects))")
    print("Aplikasi       \(ByteFormat.gigabytes(storage.applications))")
    print("File sementara \(ByteFormat.gigabytes(storage.cacheTotal))")
    for cache in storage.caches { print("  \(ByteFormat.gigabytes(cache.bytes))  \(cache.kind.name)  ~/\(cache.kind.path)") }
    print("\nWorktree")
    for item in work.items where !item.worktree.isMain {
        guard let bytes = storage.worktrees[item.worktree.path] else { continue }
        print("  \(ByteFormat.gigabytes(bytes))  \(item.worktree.path)")
    }
    if let usage = SystemScanner.usage() { print("\nSkor \(HealthScore(usage).value)") }
}

switch args.first {
case "folders":
    await printFolders(Array(args.dropFirst()))
case "map":
    await printMap()
case "apps":
    printApps()
case "installed":
    await printInstalled()
case "storage":
    await printStorage()
case "worktrees":
    await printWorktrees(Array(args.dropFirst()))
default:
    print("""
    prune: alat terminal untuk mengecek data Prune

      prune worktrees [folder] [--all]
          Cari semua repo git di folder (bawaan: home), lalu tampilkan worktree-nya
          dalam tiga kelompok. --all ikut menampilkan folder utama tiap repo.
      prune folders [folder]
          Folder tanpa git yang isinya berubah dalam 30 hari terakhir,
          atau semua proyek dan folder di dalam folder yang disebut.
      prune map
          Ukuran folder tersembunyi di home.
      prune apps
      prune installed
      prune storage
          Ukur proyek, aplikasi, file sementara, dan tiap worktree. Hanya membaca.
    """)
}
