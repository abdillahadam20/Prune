---
paths:
  - "site/**"
---

# Website

Nuxt, Tailwind and shadcn-vue. Every push to `main` puts it live at getprune.web.id. Readers do not work in IT.

- Every page and text is there in English and Indonesian: `content/en` and `content/id`, and `i18n/locales`.
- When the app changes what a page says, change the page in the same pull request. That holds most for the guides, the changelog and the privacy page.
- When the privacy page or the terms change, change their `updated` date too.
- Use the components in `app/components` before you make one.
- Pictures show made-up data, never a real computer, name or project.
- No trackers, no analytics, no scripts from elsewhere.
- Check with `pnpm typecheck` and `pnpm generate` in `site`.
