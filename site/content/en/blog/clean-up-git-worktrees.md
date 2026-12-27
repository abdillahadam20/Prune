---
title: How to clean up old git worktrees without losing work
description: Which worktrees are safe to remove, why git deletes your .env file without a warning, and what to do after a squash merge.
date: "2026-12-24"
image: /og/clean-up-git-worktrees.png
tags: [developer, disk]
---

::short-answer
Remove a worktree when its branch is merged and `git status` is clean. Check for ignored files such as `.env` first, because git deletes those without a word.
::

## See what is finished

```sh
git worktree list
git fetch
git branch --merged origin/main
```

The last line lists the branches that are completely in main. A branch you made this morning without a commit is in there too, so read the names.

## What git protects, and what it does not

We tried this with git 2.56. `git worktree remove` looks at your files like this:

::file-rows
---
rows:
  - { name: "total.ts", note: "Changed, not committed", verdict: "Git stops and warns you", tone: go }
  - { name: "notes.md", note: "New, not added yet", verdict: "Git stops and warns you", tone: go }
  - { name: ".env", note: "Listed in .gitignore", verdict: "Deleted without a message", tone: stay }
---
::

So list the ignored files first, and copy what you need. They are the lines with `!!`.

```sh
git -C ../shop-fix status --ignored --short
```

## Remove it

```sh
git worktree remove ../shop-fix
git branch -d fix/total
```

If git refuses, don't add `--force`. Look at what it found. The small `-d` is a second check, because it only deletes a merged branch.

## After a squash merge

Git says the branch is not merged, although it is:

```
error: the branch 'fix/squash' is not fully merged
```

A squash puts a new commit on main, so git does not recognise yours. Look at the pull request on GitHub. If it is merged and you added nothing after that, `git branch -D` is fine. When in doubt, keep the branch. It takes almost no space.

## Already deleted the folder?

`git worktree prune` clears the record git kept. It does not touch your files.

::try-prune{title="Prune checks all of this for you"}
[Work](/guide/work) looks at the worktrees of all your projects. Only the ones that are merged, clean and without local files of their own start ticked. It never uses `--force`.
::
