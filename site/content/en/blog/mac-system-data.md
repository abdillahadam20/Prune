---
title: Why is System Data so big on your Mac, and what can you delete?
description: What macOS counts as System Data, how to find the folders behind it, and which ones are safe to clear.
date: "2026-12-24"
---

You open System Settings, go to General, then Storage, and a grey bar called System Data takes up more room than all your photos. There is no button next to it, and clicking it explains very little.

System Data is what is left after macOS has sorted everything it recognises, such as apps, photos and documents. Caches, logs, Time Machine snapshots and the hidden folders of developer tools all end up in it. Some of that is safe to delete, and some of it holds your settings.

## See which folders are large

Most of it sits in folders that Finder hides. Paste this into Terminal to measure the usual ones. It only reads.

```sh
cd ~
du -sh Library/{Caches,Developer,Containers,pnpm} .npm .gradle 2>/dev/null
```

You will not have all of these. A Mac that never built an app has no `~/.gradle`, for example.

## What you can delete

| Folder | What it is | Safe to delete? |
| --- | --- | --- |
| `~/Library/Caches` | Temporary files of your apps | Yes, with the apps closed. They make them again. |
| `~/.npm/_cacache` | Packages npm downloaded | Yes. The next install is slower once. |
| `~/.gradle/caches` | Downloads and build results of Gradle | Yes. The next build is slower once. |
| `~/Library/Developer/Xcode/DerivedData` | What Xcode built from your projects | Yes, with Xcode closed. It builds them again. |
| `~/Library/Containers` | Data of apps, Docker's disk among them | No. Remove things from inside the app. |
| `~/Library/Application Support` | Saved data and settings | No, unless the app is gone for good. |

Leave `/System` and `/Library` alone. Nothing in there is worth the risk.

## Time Machine snapshots

If you use Time Machine, your Mac keeps snapshots of the last day on its own disk. You can list them:

```sh
tmutil listlocalsnapshots /
```

macOS removes them by itself when it needs the room, so you rarely have to do anything. They do explain why the disk can look just as full right after you delete something large.

## Old iPhone backups

A backup of an iPhone can be tens of gigabytes. Connect the iPhone, select it in Finder, and click **Manage Backups** to see the ones on your Mac. Check that you have a newer backup before you delete one.

## If the number does not go down

Empty the Trash first. Then restart, which clears temporary files and swap. The Storage page can also take a while to count again.

## Doing this with Prune

We make [Prune](/), a free and open source Mac app, and part of it is for this job. The [disk map](/guide/disk-map) measures the hidden folders and marks which ones can be cleaned, and the [Clean screen](/guide/clean) removes app caches and those of Gradle, pnpm and npm after you confirm. It does not touch DerivedData, iPhone backups or snapshots, so use the steps above for those.
