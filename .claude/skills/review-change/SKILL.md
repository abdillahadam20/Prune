---
name: review-change
description: Review a change to Prune before it is sent or merged, for safety, correctness and speed. Use for your own diff, a branch or a pull request.
---

# Review a change

Read the whole diff against `main`, and the code around it. Report only what you can explain with a way it goes wrong.

1. **Can it lose something?** Go through `.claude/rules/safety.md` line by line. Think of the seconds between looking and deleting, a second click, closing Prune halfway, and an update in the middle of work.
2. **Can someone else steer it?** A hostile project, a strange file name, an answer from the network, a message from the window.
3. **Is it right?** Empty lists, a full disk, no git, no internet, the first start, someone coming from an old version.
4. **Is it light?** No work on the main thread, no loop that wakes up more often than needed, no scan that runs twice. Measure before you call something slow or fast.
5. **Is it whole?** Both platforms, both languages, light and dark, tests, and the texts that describe it.
6. **Is it small?** Take out what nobody asked for.

For each finding: file and line, what happens, and the fix. Order them by harm. When there is nothing, say so.
