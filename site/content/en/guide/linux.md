---
title: Prune on Linux
description: How to install Prune on Ubuntu, Debian, Linux Mint and others, and what is different from the Mac.
order: 1.6
section: Start
---

You need a 64-bit PC with an Intel or AMD processor. The `.deb` file is for Ubuntu 22.04, Debian 12, Linux Mint 21, or anything later that is based on them. On another Linux, use the AppImage.

## Install the .deb

1. [Download Prune.deb](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.deb).
2. Open a terminal in the folder you downloaded it to, and run:

   ```sh
   sudo apt install ./Prune.deb
   ```

3. Open Prune from your app menu.

To remove it again, run `sudo apt remove prune`.

## Or use the AppImage

An AppImage is one file that you open without installing it.

1. [Download Prune.AppImage](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.AppImage).
2. Right-click the file, open **Properties**, and allow it to run as a program. In a terminal, that is `chmod +x Prune.AppImage`.
3. Double-click it.

If nothing happens on Ubuntu, FUSE is missing. Install it with `sudo apt install libfuse2`, or `libfuse2t64` on Ubuntu 24.04 and later.

The Work and Git screens use git. Without it, the rest of Prune works as usual.

## What is different from the Mac

| On Linux | What to expect |
| --- | --- |
| Optimize | Prune shows how much memory each open app uses. You close the app yourself. |
| Apps, instead of Uninstall | Prune lists your apps and how much room they take. You remove them in your app store. |
| Disk map | Your home folder, and `/usr`, `/var` and `/opt`. Folders that only an administrator may read are not counted. |
| Tasks that are not finished, and folders without git | You choose between the Trash and deleting for good. |

This is the first version for Linux, and few people have tried it. If something looks odd, [tell us](/feedback) which Linux you use.

## Update Prune

Prune asks GitHub once a day whether there is a new version. When there is, it opens the download page, and you install the new file the same way. You can turn off the daily check in the settings, the gear at the top right.
