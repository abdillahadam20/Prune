---
title: Uninstall
description: Rarely used apps, removed together with the files they leave behind.
order: 8
section: Screens
---

An app counts as rarely used when it shows no sign of use for three months. macOS does not always record when an app was opened; Prune then uses the date its data last changed.

![The Uninstall screen with rarely used apps.](/img/en/screen-uninstall.webp){width="1120" height="700" loading="lazy"}

Nothing is ticked for you. Tick the apps you want gone and run the plan, or click **Uninstall** on one row. Both ask first.

The row says when something is different:

| The row says | What it means |
| --- | --- |
| still open | Prune first quits the app the normal way, so save your work there. If it stays open, it is not uninstalled. When another program uses it, Prune tells you which one to close. |
| from Homebrew | Homebrew uninstalls it and deletes the app for good. The files it leaves behind go to the Trash. |
| asks for your password | macOS shows its own password window. Prune never sees what you type. |
| needs permission | Click **Allow** and turn on Prune under App Management in Privacy & Security, then open Prune again. |
| Copy brew command | Prune cannot do this one. Paste the command into your terminal. |

You can sort the list by size, name or install date.

Before anything is uninstalled, Prune lists the files each app leaves behind with their sizes. Take the tick off what you want to keep, for example when you plan to install the app again.

Some apps also keep files in folders such as `.config` and `.local`. Prune finds those by name only, and a tool with the same name may own them, so they are listed without a tick. While a program still runs from them, they stay. Stop that program and scan again if you want them gone too.
