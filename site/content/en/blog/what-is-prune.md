---
title: What is Prune? A free cleaner for Mac, Windows and Linux that asks first
description: What Prune finds, what it never touches, how it differs from cleaning by hand, and when you do not need it.
date: "2026-12-27"
image: /og/what-is-prune.png
tags: [prune, disk]
---

::short-answer
Prune is a free, open source app that shows what fills up your Mac, Windows PC or Linux PC and deletes only what you confirm. It finds caches, apps you never open, apps sitting idle in memory, and old git worktrees.
::

## What does Prune clean?

| Screen | What you find there |
| --- | --- |
| Clean | Temporary files of apps, npm, pnpm and Gradle, Docker's build cache, and copies of finished git work |
| Uninstall | Apps you have not opened for months, with the files they leave behind |
| Optimize | Apps that are open, take memory and have not been used for a while |
| Disk map | The large folders Finder or File Explorer does not show you |
| Work | Projects and folders you worked on lately, Downloads included |

What you tick on any of these screens lands in one plan at the bottom of the window. The button there says what will happen, such as **Clean 2.9 GB…**, and a second step lists every item before anything is deleted.

![The Clean screen with finished tasks and temporary files ticked.](/img/en/screen-clean.webp){width="1120" height="700" loading="lazy"}

## What does it leave alone?

Scanning only reads. Prune also keeps to a few limits when you do clean:

- Caches of apps that are open are skipped, and so are those of macOS itself.
- Your settings, passwords and saved data are not offered for cleaning.
- Work that exists nowhere else, such as uncommitted changes or a local `.env` file, is never ticked for you.
- Docker's volumes, containers and named images stay, unless you tick one yourself.

Some things cannot be brought back. Caches are deleted for good, because the app that owns them makes them again. Apps you uninstall on a Mac go to the Trash, except those installed with Homebrew. The guide lists [what can be undone](/guide/undo).

## Do you need an app for this?

Not always. If your disk is full once a year, you can [clear System Data by hand](/blog/mac-system-data) with Terminal and Finder. If one app has to go, [uninstall it yourself](/blog/uninstall-mac-apps-completely) in a few minutes.

Prune helps when it keeps happening. Developers know the pattern: every project brings its own packages, and AI coding agents leave a full copy of the project behind for each task. Checking [which worktrees are safe to remove](/blog/clean-up-git-worktrees) one at a time gets old quickly.

It will not make a healthy Mac faster. With plenty of free space and green memory pressure, there is nothing to fix.

## Is Prune free, and is it safe?

It costs nothing, has no ads and needs no account. The [source code is on GitHub](https://github.com/abdillahadam20/Prune), so anyone can check what it deletes.

What it finds stays on your computer. Prune asks GitHub once a day whether there is a new version, which you can turn off. The [privacy page](/privacy) lists everything else that goes online, and when.

Prune is still young, and few people have tried the Windows and Linux versions. Read the confirmation before you accept it.

## Why does my computer warn me about it?

macOS and Windows both warn about apps without a paid developer signature, and Prune does not have one yet. You allow it once per version. The guide shows how on [a Mac](/guide/install) and on [Windows](/guide/windows).

## What do you need to run it?

- **Mac:** macOS 14 or later, with Apple silicon or Intel.
- **Windows:** Windows 10 or 11, 64-bit.
- **Linux:** Ubuntu 22.04, Debian 12, Linux Mint 21 or later, or any other 64-bit Linux with the AppImage. The [Linux guide](/guide/linux) says what it cannot do yet.

::try-prune{title="See what is filling yours up"}
Install Prune, let it scan, and look around. Nothing changes until you confirm. [Your first clean-up](/guide) takes five steps.
::
