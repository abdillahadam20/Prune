---
name: release
description: Prepare a new version of Prune for Mac and Windows. Use when the maintainer asks to release, bump the version, or write the notes for a new version.
---

# Prepare a release

One pull request holds the whole release. When it is merged, GitHub tests and builds both apps and makes a draft. The maintainer merges, reads the draft and presses Publish.

## Pick the number

- Only fixes: raise the last number, such as 0.5.0 to 0.5.1. From 0.5.0 on, the Mac app installs such a version by itself. Never hide something new or something that asks for a decision in one.
- Anything new: raise the middle number. The app asks first, and shows the notes after the update.

## Change these together

1. `windows/Cargo.toml`: `version`. The Mac app takes its number from here too.
2. `windows/Cargo.lock`: the version of `prune` and `prune-core`.
3. `Sources/PruneCore/Support/ReleaseNotes.swift`: a new entry at the top.
4. `windows/ui/src/news.ts`: the same for Windows, without what is only for the Mac.
5. `site/content/en/changelog.md` and `site/content/id/changelog.md`: a new part, and the date in `updated`.
6. `docs/releases/x.y.z.md`: the text on GitHub. Start from the newest one and keep its Install part.

A new file in `docs/releases` starts the release once it reaches `main`, so add it only for a version that is ready.

Write for someone who uses Prune: what changed for them, in both languages, with fixes marked as fixes.

## Check

- `./scripts/test.sh` passes, and so does `pnpm build` in `windows/ui`.
- `grep -rn "x.y.z"` with the new number finds all the files above.

## Leave alone

- The file names `Prune.dmg` and `Prune-Setup.exe`. Every installed app looks for exactly these.
- The Mac certificate and the signing steps. With another certificate, installed apps refuse the update and macOS asks for every permission again.
- Merging, publishing and the Homebrew tap. The tap follows by itself after publishing.
