---
title: Clean
description: Finished tasks and the four kinds of caches the Clean screen can remove.
order: 6
section: Screens
---

Clean covers finished tasks and four kinds of caches:

| Cache | Folder |
| --- | --- |
| App caches | `~/Library/Caches` |
| Gradle | `~/.gradle/caches` |
| pnpm | `~/Library/pnpm/store` |
| npm | `~/.npm/_cacache` |

They fill up again when a tool needs them, so the next build or install is slower once. Caches of open apps and of macOS are skipped. To include an app's cache, quit the app first.
