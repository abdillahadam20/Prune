---
title: Swap used is high on your Mac. Is that a problem?
description: What swap is, which colour in Activity Monitor tells you to act, and how to bring it down.
date: "2026-12-24"
image: /og/mac-swap-used.png
tags: [memory]
---

::short-answer
Usually not. Look at the colour of the Memory Pressure graph instead of the number. Green means your Mac is fine, even with a few gigabytes of swap.
::

## Look at the colour

Open Activity Monitor, click **Memory** and look at the graph at the bottom. [Apple explains it](https://support.apple.com/guide/activity-monitor/check-if-your-mac-needs-more-ram-actmntr34865/mac) like this:

::memory-colours
---
colours:
  - { name: "Green", text: "Memory is used well. Leave it." }
  - { name: "Yellow", text: "It may need more memory at some point." }
  - { name: "Red", text: "It needs more memory. Close something." }
---
::

## What swap is

When memory is full, macOS moves the parts nobody uses to the disk. You can keep more apps open that way, but the disk is much slower. That is why an app can stutter when you go back to it.

## Bring it down

1. Click the **Memory** column to put the largest first. A browser is spread over many lines.
2. Quit what you don't use with Command-Q. Closing the window is often not enough.
3. Look for things you forgot: an Android emulator, Docker, a server in a terminal tab.
4. Still high? Restart. Swap starts from zero.

The number may take a while to drop after you quit an app. That is normal.

## Two worries you can drop

**"Swap wears out my SSD."** It does write to the disk, but in normal use you don't need to worry about it.

**"I need an app that frees memory."** macOS keeps files at hand in unused memory. Emptying it by force only makes your Mac read them again.

::try-prune{title="See which app takes the memory"}
[Optimize](/guide/optimize) adds up each app with its helpers, so a browser is one line. You pick which ones to quit, and unsaved work still gets its question.
::
