---
title: Why is System Data so big on your Mac, and what can you delete?
description: What macOS counts as System Data, how to find the folders behind it, and which ones are safe to clear.
date: "2026-12-24"
image: /og/mac-system-data.png
tags: [disk]
lead: true
---

::short-answer
System Data is everything macOS could not sort into apps, photos or documents. Caches are safe to delete. Saved data of your apps is not.
::

## Find the large folders

Finder hides most of them. Paste this into Terminal. It only measures.

```sh
cd ~
du -sh Library/{Caches,Developer,Containers,pnpm} .npm .gradle 2>/dev/null
```

It is normal that some are missing. A Mac that never built an Android app has no `.gradle`, for example.

## What can go, and what stays

Quit your apps first. These folders are all in your home folder.

::file-rows
---
rows:
  - { name: "Library/Caches", note: "Temporary files of your apps", verdict: "Apps make them again", tone: go }
  - { name: ".npm/_cacache", note: "Packages npm downloaded", verdict: "Next install is slower", tone: go }
  - { name: ".gradle/caches", note: "Downloads and builds of Gradle", verdict: "Next build is slower", tone: go }
  - { name: "Library/Developer/Xcode/DerivedData", note: "What Xcode built", verdict: "Xcode builds it again", tone: go }
  - { name: "Library/Containers", note: "Data of apps, Docker's disk too", verdict: "Clean up inside the app", tone: stay }
  - { name: "Library/Application Support", note: "Saved data and settings", verdict: "Only if the app is gone", tone: stay }
---
::

Leave `/System` and `/Library` alone.

## Still full?

- **Old iPhone backups** can be tens of gigabytes. Connect the iPhone, select it in Finder and click **Manage Backups**. Keep the newest one.
- **Time Machine snapshots** of the last day stay on your disk. macOS removes them when it needs the room.
- **The Trash** counts until you empty it. Restart after that, because it also clears swap.

::try-prune{title="Or let Prune look for them"}
The [disk map](/guide/disk-map) shows how large the hidden folders are, and [Clean](/guide/clean) removes the caches of apps, npm, pnpm and Gradle after you confirm. Free and open source.
::
