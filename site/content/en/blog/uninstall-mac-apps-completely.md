---
title: How to uninstall a Mac app completely, leftovers included
description: Dragging an app to the Trash leaves its settings and data behind. Where those files are, and how to remove them safely.
date: "2026-12-24"
image: /og/uninstall-mac-apps-completely.png
tags: [apps, disk]
---

::short-answer
Drag the app to the Trash, then look for its name in the Library folder. Move what you find to the Trash too, and wait a few days before you empty it.
::

## 1. Remove the app

Look for an uninstaller first, in the app's menu or next to it in Applications. VPNs, antivirus and audio drivers often have one, because parts of them sit somewhere else.

No uninstaller? Quit the app and drag it to the Trash.

## 2. Find what it left behind

In Finder, choose **Go > Go to Folder** and type `~/Library`. Search these folders for the name of the app or its maker.

::file-rows
---
rows:
  - { name: "Application Support", note: "Saved data, often the largest part" }
  - { name: "Caches", note: "Temporary files" }
  - { name: "Preferences", note: "Settings, in files ending in .plist" }
  - { name: "Containers, Group Containers", note: "Data of apps from the App Store" }
  - { name: "LaunchAgents", note: "Starts something when you log in" }
---
::

Some carry a code such as `com.example.notes` instead of the name. While the app is still installed, Terminal tells you which:

```sh
osascript -e 'id of app "Notes"'
```

## 3. Don't take too much

::file-rows
---
rows:
  - { name: "com.example.notes", note: "Exactly the app you removed", verdict: "May go", tone: go }
  - { name: "Google, Adobe, Microsoft", note: "Shared by every app of that maker", verdict: "Keep it if you use another one", tone: stay }
---
::

If another app starts to complain, put the folder back from the Trash.

## Installed with Homebrew?

Then remove it with Homebrew, or it will think the app is still there. With `--zap` the settings go too, for good and not to the Trash.

```sh
brew uninstall --cask name
```

::try-prune{title="Prune finds the leftovers for you"}
[Uninstall](/guide/uninstall) shows each app with its files and puts the ones you have not opened for three months first. What it moves goes to the Trash. macOS guards the Containers folder, so check that one yourself.
::
