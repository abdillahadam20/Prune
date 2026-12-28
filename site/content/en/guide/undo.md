---
title: What can be undone
description: Which actions go to the Trash, which cannot come back, and why that is safe.
order: 10
section: More
---

| Action | Can you undo it? |
| --- | --- |
| Delete a finished task | No. The folder is removed and does not go to the Trash. Its commits are safe in the main version. |
| Delete a task that is not finished, or a folder without git | Yes, if you choose the Trash and have not emptied it. The branch of a task stays either way. |
| Delete a file or folder you ticked yourself | Yes, if you choose the Trash and have not emptied it. |
| Delete a cache | No, but the tool that owns it builds it again. |
| Delete a Docker volume, container or image you ticked | No. An image can be downloaded or built again, but the data in a volume is gone. |
| Stop a server on the Mac | Yes. Start it again the way you started it before. |
| Quit an app | Yes. Open it again. |
| Uninstall an app | Yes, until you empty the Trash. The disk space comes back only after you do. |
| Uninstall an app from Homebrew | No. Homebrew deletes the app for good. Only its leftover files go to the Trash. |
