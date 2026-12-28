<p align="center">
  <a href="https://getprune.web.id"><img src="design/readme/banner.png" width="100%" alt="Your Mac grew wild. Prune it back. A Mac overgrown by a tree with folders on its branches, and scissors cutting one off."></a>
</p>

<p align="center">
  <a href="https://github.com/abdillahadam20/Prune/releases/latest"><img src="https://img.shields.io/github/v/release/abdillahadam20/Prune?style=for-the-badge&label=release&color=267A4C" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-2F6FDE?style=for-the-badge&logo=apple&logoColor=white" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-2F6FDE?style=for-the-badge" alt="Windows 10 or 11">
  <img src="https://img.shields.io/badge/Linux-.deb%20%7C%20AppImage-2F6FDE?style=for-the-badge&logo=linux&logoColor=white" alt="Linux, as a .deb or an AppImage">
  <img src="https://img.shields.io/badge/Swift-6-B9770E?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-7A5AD6?style=for-the-badge" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://getprune.web.id"><b>Website</b></a> &nbsp;&nbsp;
  <a href="https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg"><b>Mac</b></a> &nbsp;&nbsp;
  <a href="https://github.com/abdillahadam20/Prune/releases/latest/download/Prune-Setup.exe"><b>Windows</b></a> &nbsp;&nbsp;
  <a href="https://getprune.web.id/guide/linux"><b>Linux</b></a> &nbsp;&nbsp;
  <a href="https://getprune.web.id/guide"><b>Guide</b></a> &nbsp;&nbsp;
  <a href="https://getprune.web.id/feedback"><b>Feedback</b></a> &nbsp;&nbsp;
  <a href="https://github.com/sponsors/abdillahadam20"><b>Sponsor</b></a>
</p>

Prune finds what fills up your Mac, Windows PC or Linux PC: caches that rebuild themselves, apps you never open, apps sitting idle in memory, and the git worktrees your AI coding agents left behind. You see the list first, and nothing goes until you confirm.

<p align="center">
  <img src="design/readme/overview.webp" width="880" alt="Prune's Home screen: a health score, and cards for Clean, Disk, Optimize and Uninstall">
</p>

> **Status: early.** Every screen works, but few people have tried it yet. Clean deletes for good, so read the confirmation before you accept it.

## Install

### Mac

Download [Prune.dmg](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg) and drag Prune to Applications, or use Homebrew:

```sh
brew install --cask abdillahadam20/tap/prune
```

macOS blocks the first start, because Prune is not signed with a paid Apple developer account. Open System Settings, go to Privacy & Security and click **Open Anyway**. The [guide](https://getprune.web.id/guide/install) shows each step.

### Windows

Download [Prune-Setup.exe](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune-Setup.exe) and open it. Windows warns about it, because Prune has no paid signature: click **More info**, then **Run anyway**. The Windows version is new and few people have tried it. The [Windows guide](https://getprune.web.id/guide/windows) lists what is different; the rest of this page describes the Mac app.

### Linux

For Ubuntu 22.04, Debian 12, Linux Mint 21 or later, download [Prune.deb](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.deb) and install it:

```sh
sudo apt install ./Prune.deb
```

For any other 64-bit Linux, download [Prune.AppImage](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.AppImage), allow it to run as a program and open it. This is the first version for Linux: it does not close or uninstall apps yet. The [Linux guide](https://getprune.web.id/guide/linux) lists what is different.

## A look inside

| Clean | Disk map |
| --- | --- |
| <img src="design/readme/clean.webp" alt="The Clean screen with finished tasks and caches"> | <img src="design/readme/disk.webp" alt="The Disk map with the largest hidden folders"> |
| **Uninstall** | **Work** |
| <img src="design/readme/uninstall.webp" alt="The Uninstall screen with rarely used apps"> | <img src="design/readme/work.webp" alt="The Work screen with open and finished tasks"> |

## What it does

- **Work:** every git worktree on your Mac, grouped into in progress, merged and safe to remove, and needs a look. Folders without git that you changed in the last 30 days are listed too. Finished tasks start ticked. Anything else you tick yourself, and you choose between the Trash and deleting it for good. Dev servers that still run in a project are listed with their port, and you can stop them there. You can also choose which folders to check, open a task in your git app or editor, and see its pull request. Git shows what changed in any project, lets you commit and push it and start a pull request, and lists the commits on every branch.
- **Folders:** what is in Downloads or any other folder, put into groups with a reason: installers, copies of the same file, archives you already opened, old screenshots, files untouched for months. As a grid or a list, and never ticked for you.
- **Clean:** merged worktrees and regenerable caches (`~/Library/Caches`, Gradle, npm, pnpm and others), and what Docker no longer needs. Docker's volumes, containers and images can be picked one by one, and none is ticked for you.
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

## Privacy

Everything runs on your Mac. No account, no server, no telemetry. Once a day Prune asks GitHub whether there is a new version, and you can turn that off in the settings. When there is one that only fixes things, the Mac app downloads and installs it by itself, which you can turn off too. Other than that it goes online only when you ask it to: to push or pull on the Git screen, to download an update of Prune, to send the feedback you wrote, or to show pull requests through the [`gh`](https://cli.github.com) tool, which is off until you turn it on.

## Build from source

You do not need this to use Prune: [the website](https://getprune.web.id) has the finished app. This is for reading the code, changing it, or running an app you built yourself.

### Mac

Requires macOS 14 or later and Swift 6 (Xcode or the Command Line Tools).

```sh
git clone https://github.com/abdillahadam20/Prune.git
cd Prune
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

### Windows

Requires [Rust](https://rustup.rs) with the C++ Build Tools it asks for, [Node.js](https://nodejs.org) 24 and [pnpm](https://pnpm.io). In PowerShell:

```powershell
git clone https://github.com/abdillahadam20/Prune.git
cd Prune\windows
pnpm --dir ui install
cd app
..\ui\node_modules\.bin\tauri build
```

The installer is then in `windows\target\release\bundle\nsis`.

When a newer version is released, an app you built offers it too. Installing it replaces your own build.

### Linux

Requires [Rust](https://rustup.rs), Node.js 24, pnpm and [the libraries Tauri needs](https://tauri.app/start/prerequisites/#linux). Run the same four commands as on Windows, with `/` in the paths. The `.deb` and the AppImage are then in `windows/target/release/bundle`.

The Windows and Linux app lives in `windows/`: a Rust core, a Tauri shell and Vue screens. [Its plan](windows/PLAN.md) explains how it is put together.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request, and follow the [Code of Conduct](CODE_OF_CONDUCT.md).

- [Architecture guide](docs/ARSITEKTUR.md) (in Indonesian)
- Website: `site/`, Nuxt with Tailwind CSS and shadcn-vue, see [its README](site/README.md)
- Design: `design/figcraft/` holds the FigCraft file and a PNG for each screen

Found a security problem? See [SECURITY.md](SECURITY.md) and do not open a public issue.

## Support Prune

Prune is free and stays free. If it saved you some space, you can chip in through [GitHub Sponsors](https://github.com/sponsors/abdillahadam20), or [Saweria](https://saweria.co/adamabdillah20) if you are in Indonesia. A star or a bug report helps just as much.

## License

Prune is open source under the [MIT License](LICENSE). You may use it, change it and share it, at home or at work, also in something you sell. Keep the copyright notice and the license text with any copy. It comes without a warranty.

Copyright (c) 2026 Adam Abdillah
