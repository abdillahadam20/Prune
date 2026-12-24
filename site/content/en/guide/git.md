---
title: Git
description: Commit, push and open a pull request from the Git screen, or continue in another app.
order: 4
section: Screens
---

The **Git** screen works on one project folder at a time. Click the project's name to switch projects, and the branch next to it to switch between its tasks.

## Open a task in another app

For anything Prune does not do, click **Open in** on a task to continue in one you have, such as SourceGit, GitKraken, Fork, Sourcetree or VS Code.

## Commit, push and open a pull request

- **Branches** are in the menu next to the project's name. Switch the folder to another one, or create a new one from where you are. Uncommitted changes come along, and when they are in the way git refuses and nothing changes.
- **Commit** lists the files that differ from the last commit. Click one to see its lines. Tick the ones that belong together, write what you changed, and commit. Files that may hold passwords, such as `.env`, start unticked.
- **Push** sends your commits to the branch of the same name, after asking you. Prune never force-pushes.
- **Pull** brings in new commits when no merge is needed. When both sides have new commits, Prune says so and leaves the merge to your git app.
- **Pull request** opens the form on GitHub or GitLab in your browser, with the branches filled in.
- **History** shows the commits of one branch or of all of them: who made them, the full message, and what changed in each file.

Prune uses the git sign-in and hooks you already have. It has no buttons to merge, rebase or throw changes away.
