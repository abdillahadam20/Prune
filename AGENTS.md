# Working on Prune with an AI agent

Prune is a free app that cleans up a computer and tidies git work. One repository holds the Mac app, the Windows and Linux app and the website. This file is for coding agents. People start with [CONTRIBUTING.md](CONTRIBUTING.md), and its rules hold for agents too: read its "Rules for code" before the first change.

## Where things are

| Part | Folder | Made with |
| --- | --- | --- |
| Mac: logic, no SwiftUI | `Sources/PruneCore` | Swift 6, macOS 14 or later |
| Mac: windows and screens | `Sources/PruneApp` | SwiftUI |
| Mac: command line tool | `Sources/prune` | Swift |
| Windows and Linux: logic | `windows/core` | Rust |
| Windows and Linux: commands the window may call | `windows/app` | Tauri |
| Windows and Linux: windows and screens | `windows/ui` | Vue, TypeScript, Tailwind |
| Website, live from every push to `main` | `site` | Nuxt |

[docs/ARSITEKTUR.md](docs/ARSITEKTUR.md) explains the Mac layers and the steps for a new feature, in Indonesian.

## Check your work

| Changed | Run |
| --- | --- |
| Mac | `swift build` and `./scripts/test.sh` (not `swift test`: it fails without Xcode) |
| Windows screens | in `windows/ui`: `pnpm install --frozen-lockfile`, then `pnpm build` |
| Website | in `site`: `pnpm typecheck` and `pnpm generate` |
| Windows logic | in `windows`: `cargo test -p prune-core` and `cargo clippy -p prune-core --all-targets -- -D warnings` |

Without Rust, or a PC with that system, say that this part was not run. GitHub checks it in the pull request.

For anything people can see, look at the real screen, in light and dark and in both languages. The skill `look-at-the-app` says how.

## The rules for code

Read `safety.md` before any change to code, and the others when you touch their part. Claude Code loads them by itself; with another agent, open them.

| Rules | About |
| --- | --- |
| [safety.md](.claude/rules/safety.md) | deleting, git, going online, updates |
| [mac.md](.claude/rules/mac.md) | Swift and SwiftUI |
| [windows.md](.claude/rules/windows.md) | Rust, Tauri and Vue |
| [website.md](.claude/rules/website.md) | the website |
| [words-and-looks.md](.claude/rules/words-and-looks.md) | texts, screens, comments |

The five that matter most:

1. Nothing is deleted, moved, quit or uninstalled without the user's confirmation, and only from the Actions.
2. Try code that deletes on a throwaway folder, never on real files.
3. Nothing new goes online, and no telemetry.
4. No password, key, real name, private path or project in the repository.
5. Both apps do the same thing in the same words, in English and Indonesian. If not, the pull request says why.

Reuse what is there before you add something, and add no dependency without an issue.

## Skills

| Skill | For |
| --- | --- |
| [build-feature](.claude/skills/build-feature/SKILL.md) | adding or changing something |
| [fix-bug](.claude/skills/fix-bug/SKILL.md) | finding and fixing a bug |
| [review-change](.claude/skills/review-change/SKILL.md) | safety, correctness and speed before sending |
| [look-at-the-app](.claude/skills/look-at-the-app/SKILL.md) | seeing it on the Mac and in the Windows screens |
| [release](.claude/skills/release/SKILL.md) | preparing a new version |

The agent [safety-reviewer](.claude/agents/safety-reviewer.md) looks at risky changes with fresh eyes.

## Sending a change

`main` is protected. Work on a branch and open a pull request, with one change in each. The maintainer merges and publishes, never an agent. For a new version, use the skill `release`.
