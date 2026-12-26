---
name: build-feature
description: Build or change something in Prune, on Mac, Windows or both. Use when asked to add a feature, a screen, an option or a dialog, or to change how one works.
---

# Build a feature

1. **Say the goal in one sentence**, and what is not part of it. When it changes what gets deleted, what goes online or how a screen looks, show the plan and wait for a yes.
2. **Find what is there.** Look for the same thing on the other platform and for a part you can reuse. Read `.claude/rules/safety.md` and the rules of the folders you touch.
3. **Start in the core**, with a test that fails first: model, then scanner, then action. Try an action only on a throwaway folder.
4. **Then the state, then the screen**, in both languages.
5. **Do the other platform**, or write down why it does not apply.
6. **Update what tells people about it:** README, guides, privacy page. The changelog waits for the skill `release`.
7. **Check** with the commands in `AGENTS.md`, and look at it with the skill `look-at-the-app`.
8. **Review your own diff** with the skill `review-change`.

Done means: the tests ran and passed, you saw the change in the app, and you said what you could not check.
