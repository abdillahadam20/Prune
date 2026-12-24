---
title: Swap used is high on your Mac. Is that a problem?
description: What swap is, which colour in Activity Monitor tells you to act, and how to bring it down.
date: "2026-12-24"
---

Activity Monitor has a line called Swap Used, and on a busy Mac it can say several gigabytes. A high number on its own is fine. What counts is the colour of the graph beside it.

## What swap is

When memory fills up, macOS moves the parts nobody is using to the disk. That is swap. It lets you keep more apps open than would fit in memory. The disk is much slower than memory, though, so going back to an app that was moved there can take a moment.

## Look at the colour, not the number

Open Activity Monitor, click **Memory**, and look at the Memory Pressure graph at the bottom. This is [how Apple explains it](https://support.apple.com/guide/activity-monitor/check-if-your-mac-needs-more-ram-actmntr34865/mac):

| Colour | What it means |
| --- | --- |
| Green | Your Mac uses its memory efficiently. |
| Yellow | It might need more memory eventually. |
| Red | It needs more memory. |

With 4 GB of swap and a green graph, you can leave it. If the graph is yellow or red and your Mac feels slow, close something.

To see only the number, use Terminal:

```sh
sysctl vm.swapusage
```

## How to bring it down

1. In Activity Monitor, click the **Memory** column to put the largest first. A browser shows up as many separate lines, so its total is easy to miss.
2. Quit the apps you are not using with Command-Q. Closing the window often leaves the app running.
3. Look for things you forgot about, such as an Android emulator, Docker or a server in a terminal tab.
4. Restart if it stays high. Swap starts from zero again.

The number does not always drop as soon as you quit an app. macOS brings things back from the disk when they are needed, not in advance.

## Does swap wear out the disk?

Every SSD can take a limited amount of writing, and swap adds to it. For normal use this is no reason to worry. If the graph is red all day, every day, the slowness will bother you long before the disk does, and a Mac with more memory is the real fix.

You do not need an app that "frees" memory in the background. macOS uses empty memory to keep files at hand, and emptying it by force only makes your Mac read them again.

## Doing this with Prune

[Prune](/) is a free and open source Mac app we make. Its [Optimize screen](/guide/optimize) adds up each app with all its helpers, so a browser is one line, and puts the apps you have not touched for 30 minutes on top. You pick which ones to quit, and they quit the normal way, so unsaved work still gets its question.
