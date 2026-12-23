# The Prune website

A static Nuxt site: the landing page, the guide and the blog, in English and
Indonesian. It is generated once and served as plain files.

## Run it

```sh
pnpm install
pnpm dev        # http://localhost:3000, /id for Indonesian
```

## Build it

```sh
pnpm typecheck
pnpm generate   # writes .output/public
pnpm check      # checks the generated files
```

`pnpm check` needs a build first. It reads the pages in `.output/public` and
checks titles, headings, descriptions, canonicals, sharing tags, hreflang, every
internal link, anchor and picture, the two language files and the robots file.
Run it again after a build for another folder:

```sh
NUXT_APP_BASE_URL=/Prune/ pnpm generate
NUXT_APP_BASE_URL=/Prune/ pnpm check
```

## The address

The address sits in two places, both environment variables:

- `NUXT_PUBLIC_SITE_URL` sets the domain, `https://getprune.web.id` by default.
  Every canonical, hreflang, sitemap address and sharing picture follows it.
- `NUXT_APP_BASE_URL` sets the folder the site is served from, `/` by default.
  Use `/Prune/` on a github.io address.

Do not write the address anywhere else.

## Publish

Vercel builds the site from `main`. The project's root directory is `site`; the
rest is in `vercel.json`, which also fixes the pnpm version. Every page is a static
file, so there is no server to run.

## Visitor statistics

Google Analytics runs only when `NUXT_PUBLIC_GTAG_ID` is set at build time, and only
for visitors who press Allow. At Vercel it is set for Production alone, so previews and
builds on your own computer are not counted. Before that nothing is loaded from Google. A click on
a download is the event `download_app`. The footer opens the question again.

## The download button

`app/data/downloads.ts` holds every system and its files. The button reads it, so
a new system or a second file is added there only. The page is written for a Mac;
after loading, the button looks at the browser and offers what fits. A file for
Apple silicon and Intel is enough while one file runs on both.

## The download count

The line under the button asks GitHub's public API how often the files of all releases
were downloaded. Updates and repeat downloads count too, so it says downloads, not users.
When GitHub does not answer, the line leaves the number out.

## Add a guide page

Create `content/en/guide/<name>.md` and `content/id/guide/<name>.md`. Both files
need the same name and the same front matter:

```md
---
title: Disk map
description: One sentence for search engines.
order: 9
section: Screens
---

The text, in Markdown.
```

`order` puts the page in the contents list, `section` picks its group: `Start`,
`Screens` or `More`. The contents list, the previous and next links, the
breadcrumb data and the sitemap follow by themselves.

## Add a blog post

Create `content/en/blog/<slug>.md`, and `content/id/blog/<slug>.md` for the
Indonesian one:

```md
---
title: A talk about caches
description: One sentence for search engines.
date: 2026-01-31
---

The text, in Markdown.
```

`image` is optional and overrides the sharing picture. Posts are listed newest
first. While a language has no post, its blog page says so, stays out of search
engines and out of the menu; it joins both with the first post. The `sitemap`
line in `nuxt.config.ts` keeps the empty list page out until then.

## Texts

Interface texts are in `i18n/locales/en.json` and `i18n/locales/id.json`, with the
same keys in both. Words people know in English (git, branch, commit, push, pull
request, worktree, cache, Trash) stay in English in the Indonesian text.
