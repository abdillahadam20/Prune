---
title: Pull requests
description: How Prune asks GitHub which tasks were merged, and what it does with them.
order: 5
section: Screens
---

Git cannot always tell that a branch was merged, for example after a squash merge on GitHub. Click **Pull requests** at the top of the Work screen and Prune asks GitHub, through the [gh](https://cli.github.com) tool. Install it and run `gh auth login` once. Prune stores no password or token. Your open pull requests, and those merged in the last 7 days, are then listed at the top. Click one to open it on GitHub.

A squash-merged task counts as finished only when its last commit is the one GitHub merged. Its folder is then removed and its branch is kept. GitLab is not supported yet.
