import Foundation
import PruneCore

let args = Array(CommandLine.arguments.dropFirst())

switch args.first {
case "worktrees":
    let repo = URL(fileURLWithPath: args.dropFirst().first ?? FileManager.default.currentDirectoryPath)
    do {
        for wt in try WorktreeScanner.worktrees(ofRepo: repo) {
            print("\(wt.isMain ? "*" : " ") \(wt.branch ?? "(detached)")\t\(wt.path)")
        }
    } catch {
        FileHandle.standardError.write(Data("\(error)\n".utf8))
        exit(1)
    }
default:
    print("""
    prune: alat terminal untuk mengecek data Prune

      prune worktrees [repo]   daftar worktree sebuah repo
    """)
}
