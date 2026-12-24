<p align="center">
  <img src="design/logo/prune-icon.svg" width="140" alt="Prune app icon: a branch with one green bud">
</p>

<h1 align="center">Prune</h1>

<p align="center">
  <em>Tidy up the Mac your AI coding agents leave behind.</em>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-267A4C?style=flat-square" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Swift-6-267A4C?style=flat-square" alt="Swift 6">
  <img src="https://img.shields.io/badge/license-MIT-267A4C?style=flat-square" alt="MIT license">
  <img src="https://img.shields.io/badge/status-early-B9770E?style=flat-square" alt="Status: early">
</p>

Prune finds git worktrees and branches that are already merged, caches that rebuild themselves, apps sitting idle in memory, and apps you never open, then cleans them up after you confirm.

New here? The [guide](https://getprune.web.id/guide) explains every screen.

Everything runs on your Mac. No account, no server, no telemetry. Once a day Prune asks GitHub whether there is a new version, and you can turn that off in the Prune menu. Other than that it goes online only when you ask it to: to push or get updates on the Git screen, to download an update of Prune, to send the feedback you wrote, or to show pull requests through the [`gh`](https://cli.github.com) tool, which is off until you turn it on.

<p align="center">
  <img src="design/figcraft/png/01%20Ringkasan.png" width="880" alt="Prune overview screen">
</p>

> **Status: early.** Every screen works, but few people have tried it yet. Clean deletes for good, so read the confirmation before you accept it.

## What it will do

- **Work:** every git worktree on your Mac, grouped into in progress, merged and safe to remove, and needs a look. Folders without git that you changed in the last 30 days are listed too. Finished tasks start ticked. Anything else you tick yourself, and you choose between the Trash and deleting it for good. You can also choose which folders to check, open a task in your git app or editor, and see its pull request. Git shows what changed in any project, lets you commit and push it and start a pull request, and lists the commits on every branch.
- **Clean:** merged worktrees and regenerable caches (`~/Library/Caches`, Gradle, npm, pnpm and others).
- **Optimize:** memory over the last five minutes, swap, and apps that are open but unused. Apps are asked to quit like Cmd-Q, never forced, and a terminal that is running something is left alone.
- **Uninstall:** apps with no sign of use for three months, together with the files they leave behind. Apps installed by Homebrew are removed through `brew uninstall`, except the ones with parts of their own elsewhere on the Mac. Where an app needs your Mac's password, macOS asks for it in its own window; command line formulae are not listed.
- **Disk map:** the hidden folders in your home folder by size, and which of them can be cleaned.
- **Plan:** everything you tick collects in one place and runs only after you confirm.

The interface is in English and Indonesian. It follows your macOS language, and you can switch in the settings at the top right.

## Safety rules

Prune is built around rules that contributions must keep:

- Nothing is deleted without going through the Plan and a confirmation.
- Finished worktrees are removed with `git worktree remove`, never `--force`, so git refuses when there are unsaved changes.
- A worktree is left alone while a program works in it. One with work that exists nowhere else, such as uncommitted changes or an ignored `.env`, is never ticked for you. If you tick it yourself, the Trash is the first choice, its branch stays, and deleting it for good is up to you.
- Only caches that rebuild themselves can be cleaned, and never those of open apps or macOS. Settings folders are read-only.
- Apps are quit normally, never force-killed. Uninstalled apps go to the Trash.

## Build from source

Requires macOS 14 or later and Swift 6 (Xcode or the Command Line Tools).

```sh
swift build
./scripts/test.sh                       # tests; works without Xcode
swift run prune worktrees [folder]     # scan for worktrees (default: home)
swift run prune folders                # folders without git changed in the last 30 days
swift run prune map                    # sizes of hidden folders
swift run PruneApp                      # open the app
./scripts/bundle.sh                     # make dist/Prune.app
./scripts/release.sh                    # make dist/Prune.dmg for Apple silicon and Intel
```

Drag `dist/Prune.app` to Applications to use it like any other app. A build you make yourself is not signed with a Developer ID, so macOS asks for its permissions again after each rebuild.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and follow the [Code of Conduct](CODE_OF_CONDUCT.md).

- [Architecture guide](docs/ARSITEKTUR.md) (in Indonesian)
- Website: `site/`, Nuxt with Tailwind CSS and shadcn-vue, see [its README](site/README.md)
- Design: `design/figcraft/` holds the FigCraft file and a PNG for each screen

Found a security problem? See [SECURITY.md](SECURITY.md) and do not open a public issue.

## License

[MIT](LICENSE)
