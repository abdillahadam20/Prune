---
title: Work
description: Finished tasks, the folders you worked on, and what Prune keeps.
order: 3
section: Screens
---

A task here is a git worktree: a second copy of a project, made so that someone, often an AI agent, can work on one thing without touching the rest.

Work without git shows up too. **Folders that changed lately** lists folders in Desktop, Documents and Downloads where a file changed in the last 30 days. Click one to see what is in it. Prune cannot know when that work is finished, so it never ticks these folders for you.

| Group | What it means |
| --- | --- |
| In progress | A program is using it, or it has recent work that is not merged. |
| Finished, safe to delete | Everything is in the main version and nothing exists only here. |
| Needs a look | It is merged but still holds local files, it was left empty for more than 3 days, or nobody touched it for 30 days. |

Prune also says when every uncommitted file in a task is already in the main version. It still does not tick that task for you.

Each task shows where its folder is. A task without a branch of its own, such as a copy made for testing, says which branch has the same commits. If no branch has them, deleting the folder can lose them, and its page says so.

**Projects on a merged branch** lists project folders that are still on a branch whose work is already in the main version. Click one to switch branches in Git. Prune does not delete or switch anything there.

Git on your computer only knows about merges it has downloaded. Click **Pull requests** at the top to let Prune ask GitHub as well.

The round arrow next to each list checks your tasks again. That takes seconds, because sizes are not measured again.

## By folder

When your projects are in more than one folder, such as `Sites` and `Clients`, each folder gets a card with its tasks and running servers. Click a card to see only that folder, and click it again to see everything.

## Running servers

A dev server often keeps running after the work is done, for example one that Claude started in a task. Prune lists each server that has a port open and works inside one of your projects, also one you started yourself with `npm run dev`. You see what it is, its port, who started it, and how much memory it uses.

- **Open** shows the page in your browser.
- **Stop** is there on a Mac. Prune asks first, then asks the server to stop, and never forces it. On Windows, press Ctrl+C in the window where you started it, or ask Claude to stop it.

A task cannot be deleted while a server runs in it. Servers inside Docker are not in this list.

## Choose which folders to check

Click **Choose folder** and pick any folder, on an external disk too. Prune works out by itself what is inside. A git project gets one row with its branch and uncommitted files. Any other folder gets one row with its last change, latest file and size.

Your folders then replace the usual three places. Git projects are still looked for in your whole home folder, unless you click **Only check my folders** at the bottom. To go back, click **Remove from list** next to each one. The folder itself stays where it is.

Done with a folder? Open it and click **Mark as finished**. It moves to its own group, and comes back when a file in it changes.

## Tidy up a folder

Click the **Folders** card at the top, then pick Downloads, Documents, Desktop or a folder you added yourself. Prune puts what is in it into groups, so you need not check files one by one.

| Group | Why it is there |
| --- | --- |
| Installers | Usually not needed once the app is installed. |
| Same file twice | Exactly the same as another file in that folder. One stays. |
| Archives already opened | A folder of the same name is next to it. |
| Old screenshots | Older than 30 days. |
| Not opened for long | Not opened or changed for over 6 months. On Windows only changes count. |
| Everything else | Look for yourself. This group has no button to tick all. |

Nothing is ticked for you. Tick a whole group, or open it and pick files one at a time, as a grid with pictures or as a list. Then you choose between the Trash and deleting for good. Git projects, folders that belong to the system, and files that are only in iCloud or OneDrive are shown but cannot be ticked.

## See what is in a task

Click a task to see its branch, folder, size, running programs, uncommitted files and commits. From there you can open the folder in Finder or in your terminal.

![A task that is merged but kept, because its .env file exists only there.](/img/en/kept.webp){width="1120" height="700" loading="lazy"}

## Delete work that is not finished

You can tick a task or a folder yourself, also when nothing says it is finished. Prune never does that for you. After you click the green button at the bottom right, you choose between the Trash and deleting for good. The branch of a task stays. A task that a program is using, or that git has locked, cannot be ticked.

## When a finished task will not go

The page says why. Most often a local file, such as `.env`, differs from the one in your main folder. Next to each file it says what the file is: build files that are made again when needed, settings that may hold passwords, a database, or something Prune does not know. If only build files are left, you can tick the task yourself. Otherwise copy what you need, delete the file from the task, then click **Scan again**.
