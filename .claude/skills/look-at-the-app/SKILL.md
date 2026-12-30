---
name: look-at-the-app
description: See a change in the real Prune app on Mac or in the Windows screens. Use after changing anything visible, or when asked to run, preview or picture Prune.
---

# Look at the app

## Mac

`swift run PruneApp` is the quickest. There is no app bundle then, so no version, no update check and no news after an update.

For those, build the app with `./scripts/bundle.sh`. It makes `dist/Prune.app`, which has the identity of the installed Prune and shares its settings. To keep them apart, give the copy its own identity:

```sh
mv dist/Prune.app "dist/Prune Preview.app"
plutil -replace CFBundleIdentifier -string io.github.abdillahadam20.prune.preview "dist/Prune Preview.app/Contents/Info.plist"
codesign --force --options runtime --entitlements packaging/Prune.entitlements --sign - "dist/Prune Preview.app"
open "dist/Prune Preview.app"
```

Tell the user before a window opens on their screen, and close only the copy you opened. Prune scans the real computer: look, but do not run its plan.

## Windows screens

`pnpm dev` in `windows/ui` shows them in any browser, with made-up data from `src/demo.ts`. Add to the address:

| Address | Shows |
| --- | --- |
| `?update=0.11.0` | a newer version |
| `?drives=1` | a PC with one disk |
| `?icons=1` | app icons |
| `?slow=2000` | every scan 2 seconds slower |

The look, the language and what was already answered are in `localStorage`: `theme`, `glass`, `language`, `hasStarted`.

## What to look at

Light and dark, the glass look on and off, English and Indonesian, and a window of 1100 by 720 as well as a large one. Look for cut-off words, words that are hard to read, and cards that vanish into the background.
