# Prune

Prune keeps a Mac tidy when you work with AI coding agents. It finds git worktrees and branches that are already merged, caches that rebuild themselves, apps sitting idle in memory, and apps you never open, then cleans them up after you confirm.

Everything runs on your Mac. No account, no server, no telemetry.

![Prune overview screen](design/figcraft/png/01%20Ringkasan.png)

> **Status: early.** The project skeleton and the design are in place. The features are being built, starting with the worktree scanner. Nothing in this repo deletes anything yet.

## What it will do

- **Work:** every git worktree on your Mac, grouped into in progress, merged and safe to remove, and needs a look.
- **Clean:** merged worktrees and regenerable caches (`~/Library/Caches`, Gradle, npm, pnpm and others).
- **Optimize:** memory and swap over time, apps open but unused, apps that start at login.
- **Uninstall:** rarely opened apps, together with the files they leave behind.
- **Disk map:** where your disk space went, hidden folders included.
- **Plan:** everything you tick collects in one place and runs only after you confirm.

The interface is in Indonesian for now.

## Safety rules

Prune is built around rules that contributions must keep:

- Nothing is deleted without going through the Plan and a confirmation.
- Worktrees are removed with `git worktree remove`, never `--force`, so git refuses when there are unsaved changes.
- Only caches that rebuild themselves can be cleaned. Settings folders are read-only.
- Apps are quit normally, never force-killed. Uninstalled apps go to the Trash.

## Build from source

Requires macOS 14 or later and Swift 6 (Xcode or the Command Line Tools).

```sh
swift build
./scripts/test.sh                       # tests; works without Xcode
swift run prune worktrees [folder]     # scan for worktrees (default: home)
swift run PruneApp                      # open the app
```

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and follow the [Code of Conduct](CODE_OF_CONDUCT.md).

- [Architecture guide](docs/ARSITEKTUR.md) (in Indonesian)
- Design: `design/figcraft/` holds the FigCraft file and a PNG for each screen

Found a security problem? See [SECURITY.md](SECURITY.md) and do not open a public issue.

## License

[MIT](LICENSE)
