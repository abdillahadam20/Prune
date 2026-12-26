---
name: fix-bug
description: Find and fix a bug in Prune. Use for a bug report, a crash, a wrong number, something that hangs, or a failing test.
---

# Fix a bug

1. **See it happen.** Use a test, the `prune` command line tool or the app. If you cannot, ask for the version, the system and the steps instead of guessing.
2. **Find the first place that goes wrong**, not the place where it shows. Explain it in one sentence before you change anything.
3. **Write a test that fails because of it.** For something that only shows on screen, take a picture before and after.
4. **Fix it at the cause**, and look for other places that call the same code.
5. **Look at the other platform.** The two apps share their logic, so they often share the bug.
6. **Run all tests**, not only the new one.

If the bug can delete something, send something or start a program that was not agreed to, it is a security problem. Do not write about it in a public issue or pull request. Tell the maintainer and follow [SECURITY.md](../../../SECURITY.md).
