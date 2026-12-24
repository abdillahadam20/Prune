---
title: How to uninstall a Mac app completely, leftovers included
description: Dragging an app to the Trash leaves its settings and data behind. Where those files are, and how to remove them safely.
date: "2026-12-24"
---

When you drag an app to the Trash, only the app itself goes. Its settings, saved data and caches stay in your Library folder. That is handy if you plan to install it again. If you do not, they sit there for years, and for some apps they are larger than the app.

## Look for an uninstaller first

Some apps come with their own way out: an Uninstall item in their menu, or an uninstaller next to them in the Applications folder. Use it when there is one. This goes for VPNs, antivirus and audio drivers in particular, because they install parts of themselves outside the Applications folder.

For everything else, quit the app and drag it to the Trash. Do not empty the Trash yet.

## Where the leftovers are

In Finder, choose **Go > Go to Folder**, type `~/Library`, and look in these folders for the name of the app or its maker:

| Folder | What is in it |
| --- | --- |
| `Application Support` | Saved data, often the largest part |
| `Caches` | Temporary files |
| `Preferences` | Settings, in files ending in `.plist` |
| `Containers` and `Group Containers` | Data of apps from the App Store |
| `Saved Application State` | Which windows were open |
| `LaunchAgents` | Small files that start something when you log in |
| `Logs` | Logs |

Many of these are named after the app's identifier, such as `com.example.notes`, instead of its name. While the app is still installed, you can ask for it in Terminal:

```sh
osascript -e 'id of app "Notes"'
```

## Avoid deleting the wrong folder

Go by the exact name. A folder called `Google` belongs to every Google app you have, so deleting it because you removed Chrome can break Google Drive as well. The same goes for `Adobe` and `Microsoft`.

Move things to the Trash instead of deleting them, and use your Mac for a few days. If another app starts to complain, you can still put the folder back.

## Apps from Homebrew

If you installed the app with Homebrew, remove it with Homebrew, or it will think the app is still there:

```sh
brew uninstall --cask name
```

Add `--zap` to remove the settings and data that Homebrew knows about too. That does not go through the Trash, so be sure before you run it.

## Doing this with Prune

[Prune](/) is our free and open source Mac app. Its [Uninstall screen](/guide/uninstall) shows how large each app is together with its files, and puts the ones you have not used for three months first. Nothing is ticked for you, and what it moves goes to the Trash. It leaves the Containers folder alone because macOS guards it, so check that one by hand if you want everything gone.
