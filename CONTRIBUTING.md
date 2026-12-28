# Contributing to Prune

Thanks for wanting to help. This page explains how a change goes from an idea to the `main` branch, and the rules every change has to keep.

## Ways to help

- **Report a bug** with the bug report form under Issues.
- **Suggest a feature** with the feature request form. Describe the problem first, then your idea.
- **Write code** for an open issue. Issues labelled `good first issue` are a good start.
- **Improve the design or the wording.** The interface is in English and Indonesian; clearer, plainer text is always welcome in both.

## Before you write code

For anything bigger than a small fix, open an issue or comment on an existing one first, and wait for the maintainer to agree on the approach. This saves you from building something that cannot be merged.

## Setup

You need macOS 14 or later and Swift 6. Xcode is recommended because it gives you SwiftUI Previews, but the Command Line Tools are enough to build and test.

```sh
git clone https://github.com/<your-username>/Prune.git
cd Prune
swift build
./scripts/test.sh
swift run PruneApp
```

Read the [architecture guide](docs/ARSITEKTUR.md) once. It explains the three layers (core, CLI, app) and the recipe for adding a feature.

## How to send a change

1. **Fork** the repository and clone your fork.
2. **Create a branch** from `main` with a short name: `fix/worktree-detached-head`, `feat/swap-history`, `docs/readme-typo`.
3. **Make one change per pull request.** A PR that fixes a bug and also refactors three files is hard to review. Split it.
4. **Add or update tests** for anything in `PruneCore`. Scanners need a test that parses sample output.
5. **Check it works:** `swift build` and `./scripts/test.sh` pass, and you ran the app or the `prune` CLI to see your change.
6. **Open a pull request** against `main` and fill in the template. Link the issue it closes.
7. **Respond to review.** The maintainer may ask for changes. Push new commits to the same branch; the PR updates by itself.

Pull requests are merged with squash, so your branch can have as many small commits as you like.

## Rules for code

These keep Prune safe and simple. A PR that breaks one of them will not be merged.

**Safety**
- Code that deletes, moves, quits or uninstalls anything lives only in `Sources/PruneCore/Actions`.
- Actions that delete or quit run only from the Plan, after the user confirms. Stopping one server has its own question. Never on launch, never on a timer.
- `GitWriter` commits, pushes and updates only when the user clicks. It never forces, rewrites history or throws changes away, and a push asks first.
- Never pass `--force` to `git worktree remove`, and never delete a branch that is not merged.
- Work that is not finished is never ticked for the user. They pick it, and the confirmation offers the Trash first and deleting for good second.
- Only caches that rebuild themselves may be cleaned, and Docker images without a name that nothing uses. A Docker volume, container or image with a name goes only when the user ticked that one and nothing uses it. Anything else is read-only in the app.
- Test destructive code on a throwaway repo or folder, never on your real data.

**Privacy**
- No network requests, analytics or telemetry. Exceptions: the opt-in GitHub check through the `gh` CLI, the check for a new version and its download, feedback the user wrote and pressed Send for, and `git fetch` or `git push` when the user clicks for them.
- No code that assumes a specific machine, user name, folder layout or account.

**Structure**
- Logic goes in `PruneCore`, which does not import SwiftUI. Views in `PruneApp` only display state and call into the core.
- Code, file names and comments are in English. Text the user sees is written in both languages with `tr("English", "Indonesian")`.
- No new third-party dependencies without agreeing on it in an issue first.

## Commit messages

Write a short summary line in the imperative ("Add swap history to Optimize"), then a blank line and a few lines on why, if it is not obvious.

## AI-assisted contributions

You may use AI tools. You are still the author: you must understand every line you submit, have run it, and be able to explain it in review.

## License

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE), the same license as the project.

## Code of Conduct

Everyone taking part in this project follows the [Code of Conduct](CODE_OF_CONDUCT.md).
