---
title: How to clean up old git worktrees without losing work
description: Which worktrees are safe to remove, why git deletes your .env file without a warning, and what to do after a squash merge.
date: "2026-12-24"
---

A git worktree is a second folder of the same project on another branch. They pile up quickly, more so if you let AI agents work on several tasks at once. Each one that you ran an install in has its own `node_modules`, so ten forgotten worktrees can take many gigabytes.

`git worktree remove` protects some of your files and not others. We tried each case below with git 2.56.

## See what you have

```sh
git worktree list
git fetch
git branch --merged origin/main
```

The first line lists the folders and their branches. The last one lists the branches that are completely in the main version. Use `origin/master` if that is what your project has. A worktree on one of those branches is a candidate to go.

A branch you just made, without any commits, is in that list too. Check that you did not start on it this morning.

## What git warns you about

If a worktree has changed files or new files that git does not know, git refuses:

```
fatal: '../shop-fix' contains modified or untracked files, use --force to delete it
```

Do not add `--force` out of habit. Go to that folder and run `git status` first.

## What git deletes without a word

Files that are in `.gitignore` do not count as untracked. We made a worktree with a `.env` file in it, ignored as usual, and ran `git worktree remove`. The folder was gone, `.env` included, with no message.

So list the ignored files before you remove a worktree:

```sh
git -C ../shop-fix status --ignored --short
```

Lines with `!!` are ignored files. `node_modules/` and `dist/` can go. Compare a `.env`, a local database or your notes with the ones in your main folder, and copy what is missing.

## Remove it

```sh
git worktree remove ../shop-fix
git branch -d fix/total
```

The small `-d` only deletes a branch that is merged, so it is a second check.

## After a squash merge

If your team squashes pull requests, git cannot see that the branch was merged. The commit on main is a new one. The branch is missing from `git branch --merged`, and `git branch -d` says it is not fully merged:

```
error: the branch 'fix/squash' is not fully merged
```

Look at the pull request on GitHub. If it is merged and you did not commit anything after that, you can delete the branch with `git branch -D`. If you are not sure, keep the branch. It takes almost no space, and the folder is what you wanted to get rid of.

## You already deleted the folder

Then git still remembers it. Clear those records with:

```sh
git worktree prune
```

This does not delete any files. Add `-n -v` to see what it would do first.

## Doing this with Prune

We built [Prune](/), a free and open source Mac app, because we kept doing these checks by hand. Its [Work screen](/guide/work) looks at the worktrees of all your projects at once. Only those that are merged, with nothing uncommitted and no local files that differ from your main folder, start ticked. The others show the reason they stay. Prune never uses `--force`.
