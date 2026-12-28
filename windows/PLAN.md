# Prune for Windows: plan

Goal: everything the Mac app does, on Windows 10 (22H2) and 11, with the same look and the same promises. The Mac app stays SwiftUI and does not change.

## Shape

- `windows/core`: Rust library. Scanners, actions and models, with the same names as `PruneCore`. No UI. Whatever does not need Windows (git, sizes, the plan) also builds and is tested on macOS.
- `windows/app`: Tauri 2 shell. Only passes commands and events between the core and the screens.
- `windows/ui`: Vue 3, TypeScript, Tailwind. Same colours, texts and layout as the Mac app, in English and Indonesian: the menu in a black bar at the top centre, a row of cards on every screen, and the plan in a bar at the bottom.
- GitHub Actions on `windows-latest` runs the tests, builds the installer and takes pictures of every screen from made-up data.

## Screen by screen

| Screen | Same as on the Mac | Different on Windows |
| --- | --- | --- |
| Home | Score, processor and memory graphs, a card per screen, the scan | Swap becomes the page file. The summary of the PC comes from the registry and the state of the disks from Windows' own disk tool, both without administrator rights; what Windows does not tell is left out |
| Work | Worktrees, folders without git, pull requests through `gh`, folders the user chose, a page for each | Open in File Explorer, Terminal, or a git app or editor that is installed. Windows, installed programs and AppData are never listed as work, whatever folder is chosen. Running servers have no Stop button: Windows can only send Ctrl+C to everything in the same window, Claude too, or end a program by force. So Prune says where to stop it |
| Git | Changes, history per branch, commit, pull, push, branches | Git may be missing: say so and link to it |
| Clean | Finished worktrees, npm, pnpm, Gradle | App caches are listed one by one, see below |
| Optimize | Memory graph, idle apps, quit normally | Closing is `WM_CLOSE`, never `TerminateProcess`. The start-up list reads the Run keys and the Startup folders; switching off happens in Settings |
| Uninstall | Rarely used apps, never pre-ticked | Closes an open app the normal way first, then runs the app's own uninstaller, see below |
| Disk map | Biggest folders, what is safe | Other folders, other explanations. Every disk with a letter has its own map |
| Updates | Daily check, a button, one click | Replaces itself through the installer |

## What must not be copied blindly

1. **Deleting a worktree that is in use.** Windows refuses to delete open files, so `git worktree remove` can stop halfway. Before calling git, Prune renames the folder and renames it back: Windows refuses that when anything inside is open, and then nothing has been touched. Never `--force`. A task that is not finished is never ticked for the user; when they tick it, the question offers the Recycle Bin first and deleting for good second, and the branch stays.
2. **Links.** Junctions and symlinks are never followed, neither when measuring nor when deleting. Check the reparse attribute, not only "is symlink".
3. **OneDrive.** Files that are only in the cloud take no space. Read attributes only: opening one would download it.
4. **App caches.** Windows has no folder that holds only caches; `AppData\Local` also holds real data. So there is a fixed list: the user's `Temp` (only entries untouched for a week, like Windows' own Disk Cleanup), and the `Cache`, `Code Cache` and `GPUCache` folders of known browsers and Electron apps, only while that app is closed.
5. **Uninstall cannot be undone.** Mac apps go to the Trash; Windows apps have their own uninstaller. The dialog must say so. Leftover folders go to the Recycle Bin, only on an exact name match, and only those left ticked in the question. Prune never runs a silent uninstall and never edits the registry.
6. **Paths.** Compare without case, accept paths over 260 characters, and expect `/` from git and `\` from Windows.
7. **Admin rights.** Prune never asks for them. What needs them is shown with the reason.

## Releases

The Mac app updates from the release marked Latest and needs `Prune.dmg` in it. So a Windows build always goes into the same release, next to the dmg, under the same version, renamed to exactly `Prune-Setup.exe`: the app looks for that name when it updates. A Windows-only release must never be marked Latest.

The installer is per user, so no admin prompt. It is not signed, so SmartScreen warns the first time; the guide will show the way around it.

## Order

1. Skeleton: core, shell, one screen, and Actions building an installer.
2. Everything that only reads: all scanners and all seven screens.
3. Everything that changes something, each with tests on throwaway data: Clean, worktrees, Git, Optimize, Uninstall.
4. Updates, installer, guide and download button on the site.
5. A person tries it on a real Windows PC. No release before that.
