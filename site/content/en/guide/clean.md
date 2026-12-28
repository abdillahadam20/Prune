---
title: Clean
description: Finished tasks and the four kinds of caches the Clean screen can remove.
order: 6
section: Screens
---

Clean covers finished tasks and four kinds of caches:

| Cache | Folder |
| --- | --- |
| App caches | `~/Library/Caches` |
| Gradle | `~/.gradle/caches` |
| pnpm | `~/Library/pnpm/store` |
| npm | `~/.npm/_cacache` |

They fill up again when a tool needs them, so the next build or install is slower once. Caches of open apps and of macOS are skipped. To include an app's cache, quit the app first.

To see what is in a row, click the arrow at its end. The names under **Details** in the plan are shortcuts too: click one, and Prune goes to where it is.

## Docker

When Docker is running, Clean also shows what it can miss:

- **Docker build cache:** steps kept from earlier builds. The next build takes longer once.
- **Old Docker images:** images without a name that no container uses. Prune does not tick these for you.

Click **Containers, volumes and images** to choose the rest one by one. Nothing there is ticked for you, and what a container uses cannot be ticked. Stop a running container in Docker first.

- **Volumes** hold data, such as a database. A deleted volume cannot be brought back, so check its name first.
- **Containers:** what was changed inside one is gone, but its volumes stay.
- **Images** are downloaded again when needed. One you built yourself has to be built again.

Prune asks Docker itself to delete, and only the Docker on your own computer. Docker keeps everything in one large file, so your Mac gets the room back after a few minutes. On Windows that file can stay large for longer.
