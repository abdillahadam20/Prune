---
paths:
  - "Sources/**"
  - "Tests/**"
  - "Package.swift"
---

# Mac code

## Where it goes

| Part | Holds | May not |
| --- | --- | --- |
| `PruneCore/Models` | plain data: `struct` and `enum`, `Sendable` | read the disk |
| `PruneCore/Scanners` | reading the computer | change anything |
| `PruneCore/Actions` | everything that changes something | import SwiftUI |
| `PruneCore/Support` | git, sizes, formats, languages | import SwiftUI |
| `PruneApp/App` | shared state, the window, settings, updates | hold rules that belong in the core |
| `PruneApp/Features/<Screen>` | one folder per screen | run git or read the disk |
| `PruneApp/DesignSystem` | what two or more screens use | know a screen |

## Do

- Split reading from understanding: one function runs the command, another turns its text into data. The second gets a test with sample text.
- Make states an `enum` with a value for each case, so a wrong combination cannot be written.
- Do slow work with `async`, off the main actor. A scan must never freeze the window.
- Keep `@State` for one screen, and `AppState` for what several need.
- Give a command that can hang a `timeout`.
- Use what is there: `AskDialog`, `RowStyle`, `QuietButtonStyle`, `ToolCards`, `SidePanel`, `ByteFormat`, `Shell`.
- Split a view that grows past about 150 lines.

## Don't

- Add a package. Swift and macOS have what Prune needs.
- Use `try!`, `as!` or `!` on anything from the disk, a command or the network. A fixed address in the code is fine.
- Hide an error with `try?` when the user would want to know. For reading something optional it is fine.
- Write a colour in a view. Add it to `Theme` with a light and a dark value.
- Use an API newer than macOS 14 without `if #available`.
- Assume a user name, a folder layout, Homebrew or Xcode.
