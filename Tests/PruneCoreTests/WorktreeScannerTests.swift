import Testing
@testable import PruneCore

@Test func parsesMainAndLinkedWorktrees() {
    let porcelain = """
    worktree /Users/me/app
    HEAD 1111111111111111111111111111111111111111
    branch refs/heads/main

    worktree /Users/me/app-fix
    HEAD 2222222222222222222222222222222222222222
    branch refs/heads/fix/photo-gallery

    worktree /Users/me/app-detached
    HEAD 3333333333333333333333333333333333333333
    detached

    """
    let worktrees = WorktreeScanner.parse(porcelain: porcelain)

    #expect(worktrees.count == 3)
    #expect(worktrees[0] == Worktree(path: "/Users/me/app", head: "1111111111111111111111111111111111111111", branch: "main", isMain: true))
    #expect(worktrees[1].branch == "fix/photo-gallery")
    #expect(worktrees[1].isMain == false)
    #expect(worktrees[2].isDetached)
}

@Test func emptyOutputHasNoWorktrees() {
    #expect(WorktreeScanner.parse(porcelain: "").isEmpty)
}
