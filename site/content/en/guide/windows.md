---
title: Prune on Windows
description: How to install Prune on Windows 10 or 11, and what is different from the Mac.
order: 1.5
section: Start
---

You need Windows 10 or 11, 64-bit, on an Intel or AMD processor. Windows 11 on ARM can run apps like this too, but we have not tried Prune there yet. You do not need to be an administrator: Prune installs for your own account only.

## Install

1. [Download Prune-Setup.exe](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune-Setup.exe) and open it.
2. Windows shows **Windows protected your PC**, because Prune is not signed with a paid certificate. Click **More info**, then **Run anyway**.
3. Follow the installer and open Prune from the Start menu.

The Work and Git screens use git. Without it, the rest of Prune works as usual.

## What is different from the Mac

| On Windows | What to expect |
| --- | --- |
| Uninstall | Prune opens the app's own uninstaller. That cannot be undone. What the app leaves behind is listed first, and what you leave ticked goes to the Recycle Bin. |
| Microsoft Store apps | Not listed. Remove them in the Windows settings. |
| Caches | The caches of a browser or app are only cleaned while it is closed. |
| Tasks that are not finished, and folders without git | You choose between the Recycle Bin and deleting for good. |

Everything else in this guide also applies to Windows. Where it says Trash, read Recycle Bin.

## Update Prune

Prune asks GitHub once a day whether there is a new version, and asks whether you want it when there is. Choose **Update** to download and install the update. You can turn off the daily check in the settings, the gear at the top right.
