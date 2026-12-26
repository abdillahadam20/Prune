# Working on Prune with an AI agent

Prune is a free app that cleans up a computer and tidies git work. One repository holds the Mac app, the Windows app and the website. This file is for coding agents. People start with [CONTRIBUTING.md](CONTRIBUTING.md), and its rules hold for agents too: read its "Rules for code" before the first change.

## Where things are

| Part | Folder | Made with |
| --- | --- | --- |
| Mac: logic, no SwiftUI | `Sources/PruneCore` | Swift 6, macOS 14 or later |
| Mac: windows and screens | `Sources/PruneApp` | SwiftUI |
| Mac: command line tool | `Sources/prune` | Swift |
| Windows: logic | `windows/core` | Rust |
| Windows: commands the window may call | `windows/app` | Tauri |
| Windows: windows and screens | `windows/ui` | Vue, TypeScript, Tailwind |
| Website, live from every push to `main` | `site` | Nuxt |

[docs/ARSITEKTUR.md](docs/ARSITEKTUR.md) explains the Mac layers and the steps for a new feature, in Indonesian.

## Check your work

| Changed | Run |
| --- | --- |
| Mac | `swift build` and `./scripts/test.sh` (not `swift test`: it fails without Xcode) |
| Windows screens | in `windows/ui`: `pnpm install --frozen-lockfile`, then `pnpm build` |
| Windows logic | in `windows`: `cargo test -p prune-core` and `cargo clippy -p prune-core --all-targets -- -D warnings` |

Without Rust or a Windows PC, say that this part was not run. GitHub checks it in the pull request.

For anything people can see, look at the real screen, in light and dark and in both languages. The skill `look-at-the-app` says how.

## Never

- Delete, move, quit or uninstall anything outside `Sources/PruneCore/Actions` and its Windows counterparts, or without the user's confirmation in the app.
- Try code that deletes on real files. Use a throwaway folder or repository, as the tests do.
- Add a network request, analytics or telemetry beyond the exceptions in CONTRIBUTING.md.
- Let the window hand an address or a command to the Windows side. The window picks from a fixed list, and Rust holds the addresses.
- Put a password, a key, a certificate, or somebody's name, path or project in the repository. Pictures and tests use made-up data.

## How it is written

- Both apps do the same thing in the same words. A change to one needs the other, or a line in the pull request that says why not.
- Every text the user sees goes through `tr("English", "Indonesia")`. The Indonesian is casual, with "kamu", and avoids technical words.
- Code, file names and comments are in English. A comment says why, not what.
- Colours come from `Theme.swift` and `windows/ui/src/style.css`. Each has a light and a dark value, and some have one for the glass look.
- Reuse what is there before you add something. No new dependency without an issue.

## Sending a change

`main` is protected. Work on a branch and open a pull request, with one change in each. The maintainer merges and publishes, never an agent. For a new version, use the skill `release`.
