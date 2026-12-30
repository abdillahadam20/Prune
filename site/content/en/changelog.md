---
title: What's new
description: What changed in each version of Prune, for Mac, Windows and Linux.
updated: "2026-12-30"
---

Prune tells you when there is a new version. You can also check with the gear at the top right.

## 0.10.0

Uninstall leaves less behind on a Mac, and Work shows what is merged and where it is.

- **Uninstall on the Mac.** Some apps keep files in folders such as `.config` and `.local`. Prune now shows them too. What it knows only by its name is not ticked, because another tool could own it. While a program still runs from there, those files stay.
- **Where a task is.** Each task in Work shows the place of its folder.
- **Copies without a branch.** A copy without a branch of its own, such as one made for testing, now says which branch has the same commits. If none has them, Prune warns that they can be lost.
- **Projects on a merged branch.** A new list in Work shows project folders that are still on a branch whose work is already in the main version. Click one to change branch in Git. Prune deletes and moves nothing there. Turn on **Pull requests** to find the ones merged on GitHub too.

## 0.9.0

The first version for Linux, and a safer and faster scan on every system. Please update, because this version also closes security holes.

- **Linux.** Prune is there as a `.deb` for Ubuntu, Debian and Linux Mint, and as an AppImage for others. It cleans caches and finished work, and shows your disk, git projects and apps. It does not close or uninstall apps yet. [How to install it](/guide/linux).
- **Safer.** A project made to do harm could start commands on a Mac, or write over files on a Mac or a Windows PC, when Prune scanned it. Both are closed.
- **Faster.** Prune reads many tasks of one project several at a time. On a Mac, 30 of them took 3 seconds where it was 9.
- **Quieter.** The Git screen does less while you work in another app.

## 0.8.0

Know which folder a task is, and what you would lose with it.

- **Folder names.** Work shows the folder of each task next to its project. The title comes from the branch, so it could differ from the name you see in Finder or File Explorer.
- **What a file is.** Open a task, and each file that exists only there says what it is: build files that are made again, settings that may hold passwords, a key, a database, or something Prune does not know. If only build files are left, Prune says so. It still does not tick the task for you.
- **Fireworks** beside the tree while Prune scans, until 5 January. They follow **Holiday decorations** in the settings, and hang still if your computer is set to less motion.
- **Fixed on the Mac:** the word Memory broke in two at the top of a smaller window.

## 0.7.0

See what still runs in your projects, and choose what goes from Docker.

- **Running servers.** Work lists the dev servers that still run in your projects: what it is, its port, and whether Claude or a terminal started it. Open the page, or stop the server on a Mac. On Windows, Prune tells you where to stop it.
- **By folder.** Projects are grouped by the folder they are in, with how many tasks are in progress, finished or to look at. Click a folder to see only that one.
- **Check again.** A button on each list on Work reads your tasks again in seconds, without a full scan.
- **Clearer tasks.** Uncommitted files are always counted, also while a program uses the task. Prune now says when a task was left empty, or when all its files are already in the main version.
- **Docker, one by one.** Pick which volumes, containers and images to delete. Nothing is ticked for you, and what is in use cannot be ticked. A deleted volume cannot be brought back.

## 0.6.0

Room back from Docker, and a clearer Clean screen.

- **Docker.** Clean shows what Docker no longer needs: its build cache, and old images without a name. Volumes and containers are never touched. Docker has to be running.
- **See inside.** See what is inside each row on Clean, and click a name in the plan to go to where it is.
- **Clean button.** After a clean-up, the Clean button comes back by itself when you tick something or go to another screen.

## 0.5.0

A new glass look, and updates that take less work.

- **Glass look.** Only the cards are glass now, over a few soft colours. It looks the same on the Mac and on Windows, and your wallpaper no longer makes words harder to read.
- **Small fixes install themselves on the Mac.** A version that only fixes things, such as 0.5.1, is installed while you are not using Prune. You can turn this off in the settings.
- **A question about new versions.** Prune asks whether you want to update. Choose Later, and it asks again after a week.
- **What's new.** After an update that brings something new, Prune shows once what changed, and how you can support it.

## 0.4.1

A small fix for the glass look.

- **Glass look on the Mac.** It only showed after opening Prune again. Now the window changes as soon as you switch it on or off.
- **Snow.** On the Mac and Windows, the Christmas snow keeps falling while you use Prune. It rests when you go to another app.

## 0.4.0

Prune now helps with ordinary folders too, on the Mac and on Windows. Please update, because this version also closes a security hole.

- **Look through any folder.** Open Work, then Folders. What is in Downloads, Documents, Desktop or a folder of your own is put into groups, each with a reason: installers, copies of the same file, archives you already opened, old screenshots, and files nobody touched for months.
- **Grid or list.** See files as pictures or as rows, by size, age or name, and look at one large before you decide.
- **You decide.** Nothing is ticked for you. What you tick goes to the Trash or Recycle Bin, or is deleted for good if you choose that.
- **A short tour** for new users. You can open it again from the settings.
- **A glass look,** light or dark. Prune asks once whether you want to try it, and you can go back at any time.
- **Holiday decorations** from 15 December to 5 January: lights, snow and a hat on your score. You can turn them off in the settings.
- **Security.** A git project can name programs in its own settings, and git would start them while Prune scanned that project. Prune now reads projects without starting them. On the Mac, an update is also only installed when it is signed with the same certificate as the version you have.

## 0.3.1

Fixes for Uninstall on the Mac. Nothing changes on Windows.

- **Scrolling.** Lists can be scrolled while Prune is busy uninstalling or cleaning up.
- **Apps in use.** When another program keeps an app from being uninstalled, Prune says which one, and no longer waits half a minute first.
- **Permission.** An app that needs permission has an **Allow** button that opens the right settings.

## 0.3.0

25 December 2026

Much of this version came from the first person who tried Prune on Windows.

- **Dark mode.** You choose it in the settings. Light stays the standard.
- **Every disk.** The Disk map shows each disk and how much is free, where it used to show only the main one.
- **About your computer.** Model, processor, memory, system version and disks are at the bottom of Home.
- **At startup.** Programs that open together with your computer are listed under Optimize. From there you can open where they are or find out what they do.
- **Uninstall.** Sort apps by size, name or install date, and choose which leftover files go too.
- **Memory.** After closing apps, Prune shows the memory before and after. The old number could be higher than what really came back.
- **Sizes on Windows** now match File Explorer.
- **Permissions on the Mac.** A scan stays out of the folders of Apple Music and Photos, which made macOS ask for access. Every version is now signed with the same certificate, so macOS can remember your answers after an update. It may ask once more after this one.

## 0.2.0

24 December 2026

- **The first version for Windows** 10 and 11, with the same seven screens.
- **A new look on the Mac.** The menu moved to the top, and Home starts with one scan button.
- **Work.** Tick any task or folder yourself, then choose the Trash or deleting it for good.
- **Uninstall** on the Mac also takes apps from Homebrew, apps that are still open and apps that need your Mac's password.
- **Git** shows the history of every branch.
- **Feedback** can be written and sent inside the app.

## 0.1.0

23 December 2026

The first version, for the Mac: Work, Git, Clean, Optimize, Uninstall and Disk map.
