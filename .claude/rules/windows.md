---
paths:
  - "windows/**"
---

# Windows code

`windows/core` is Rust without a window, with the same names as `PruneCore`. `windows/app` only passes commands on. `windows/ui` is Vue. [windows/PLAN.md](../../windows/PLAN.md) says how each screen differs from the Mac and why.

## Rust, do

- Start programs with `shell::command`, which shows no console window. Start git only through `shell.rs`.
- Return `Option` or `Result` with a small `enum` of problems. The screen turns a problem into words.
- Wrap slow work in a command with `background`, so the window stays alive.
- Compare paths without case. Expect both slashes, and paths over 260 characters.
- Put code that needs Windows behind `#[cfg(windows)]`, so the rest is tested on any computer. Linux uses the same crates: `linux.rs`, `desktop.rs`, `packages.rs` and `trash.rs` are its own.
- Give every `unsafe` a `SAFETY:` line that says why it holds.

## Rust, don't

- `unwrap()` or `expect()` on anything from outside. In tests it is fine.
- Take an address, a program or a command line from the window. The window sends a choice from a fixed list.
- Ask for administrator rights, or end a program with `TerminateProcess`.
- Open a file that is only in OneDrive: that downloads it. Read its attributes.

## Vue, do

- Screens are written for Windows. `windows/ui/src/system.ts` knows the system and swaps names such as Recycle Bin; open the demo with `?os=linux` to see it.
- `<script setup lang="ts">`, with typed props and emits.
- Call Rust only through `src/api.ts`. A new command also needs a made-up answer in `src/demo.ts`, and its name in `main.rs`.
- Use the colour names from `style.css`, such as `bg-solid` and `text-dim`.
- Use a real `<button>` and `<dialog>`, and give an icon without words an `aria-label`.

## Vue, don't

- `any`, `v-html`, or a colour written in a component.
- Loosen the `csp` or add permissions in `windows/app`.
- Add a package for something a few lines can do.
