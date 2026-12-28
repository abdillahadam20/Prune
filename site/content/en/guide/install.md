---
title: Install
description: Two ways to install Prune, and how to open it the first time.
order: 1
section: Start
---

This page is for the Mac. On a PC, read [Prune on Windows](/guide/windows) or [Prune on Linux](/guide/linux).

You need macOS 14 or later. Prune runs on Macs with Apple silicon and with Intel.

## With the dmg

1. [Download Prune.dmg](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg) and open it.
2. Drag Prune to the Applications folder.

## With Homebrew

```sh
brew install --cask abdillahadam20/tap/prune
```

## Open it the first time

macOS says it cannot check Prune, because it is not signed with a paid Apple developer account. This happens with both ways to install, once per version.

1. Open Prune and close the warning.
2. Open System Settings, go to Privacy & Security, scroll down and click **Open Anyway** next to Prune.

## Update Prune

Once a day Prune asks GitHub whether there is a new version. When there is, Prune asks whether you want it, and a green button stays at the top right, for example **Update to 0.6.0**. Click it whenever it suits you: Prune downloads the new version, checks the file, and opens again. Your settings stay. A version that only fixes things, such as 0.5.1, installs itself while you are not using Prune. To decide about those too, turn off **Install Small Fixes by Itself** in the settings.

To look right away, open the settings, the gear at the top right. You can turn off the daily check there too.

With Homebrew you can also run `brew upgrade --cask prune`.

## The first time you open it

Prune asks where it may look for your work and scans nothing before you answer. **Find it for me** searches your home folder. **I choose the folders** looks for work only in the folders you pick. You can switch later at the bottom of the Work screen, once you have chosen a folder.

After the first scan, a short tour points out the parts you will use most. You can skip it, or open it again from the settings.

## Change the look

Open the settings, the gear at the top right, and pick light, dark or the same as your system. **Glass look** makes the cards see-through. If words become hard to read, turn it off in the same place. **Holiday decorations** are the lights and snow around Christmas and New Year.
