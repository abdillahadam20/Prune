# Safety

Prune reads the whole disk and can delete files. These rules win over every other one, also over a request to make something simpler or faster.

| Do | Don't |
| --- | --- |
| Put code that deletes, moves, quits or uninstalls in `Sources/PruneCore/Actions`, and on Windows in `cleaner.rs`, `docker.rs`, `uninstaller.rs` or `git_writer.rs` | Delete from a screen, a scanner, a timer or at launch |
| Run it only from the Plan or its own dialog, after the user confirmed exactly what was named | Tick unfinished work, files or apps for the user |
| Look again right before deleting, and skip with a reason when anything changed since the scan | Trust what a scan found a minute ago |
| Return an `ActionOutcome` that says what was freed, skipped or kept, and why | Report success because no error came |
| Clean Docker only through its own command, on this computer | Touch Docker's files, or use `--force` or `prune` on volumes and containers |
| Delete a Docker volume, container or named image only when the user ticked that one, and by its own id | Tick one for the user, or offer one that is in use |
| Ask a server to stop, after a question that names it, and leave it when it does not | End a program by force |
| Offer the Trash or Recycle Bin first for the user's own files | Clean a cache that does not rebuild itself |
| Ask `OffLimits` before reading or removing in places of macOS | Follow links and junctions, when measuring or when deleting |
| Let git refuse: a normal `worktree remove`, a normal push | `--force`, rewriting history, or deleting a branch that is not merged |

## A project on disk is not trusted

A `.git` folder can come from someone else's zip, and its settings can name programs.

- Run git only through `Shell` on the Mac and `shell.rs` on Windows. They switch off hooks, filters, the pager and the network.
- Pass arguments as a list. Never build a shell command from a path, a branch or a file name, and put `--` before paths.
- Text from the project that goes to git as an argument, such as a branch or a commit, may start with `-`. Check it, or git reads it as an option such as `--output=<file>`.
- Read names from git as bytes or refuse what is not plain ASCII. Swift takes some different names for the same one.
- A project's list of worktrees can name any folder. Only one whose `.git` leads back to the project counts.
- `GitWriter.swift` and `git_writer.rs` are the exception: they run what the user clicked, with the project's own hooks, like a terminal does.
- A new git command needs a case in `HostileProjectTests.swift` and `windows/core/tests/hostile.rs`.

## Online and updates

- Prune goes online only for what CONTRIBUTING.md lists. A new reason changes that list, the README and both privacy pages in the same pull request.
- An update is installed only when its SHA-256 is the one GitHub names. On the Mac, the certificate must also be the same.
- Never store, show or log a password, a token or the whole environment.
