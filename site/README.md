<p align="center">
  <a href="https://getprune.web.id"><img src="public/img/prune-icon.svg" width="88" alt=""></a>
</p>

# The Prune website

[getprune.web.id](https://getprune.web.id) is the home of [Prune](../README.md), a free and
open source Mac app that cleans up disk space, memory, unused apps and old git worktrees.
This folder holds the landing page, the guide, the blog and the feedback page, all in
English and Indonesian.

It is a static site: Nuxt writes every page to a file once, and the host only serves
those files. Without JavaScript everything can still be read.

| Part | Where it is |
| --- | --- |
| Landing page | `app/pages/index.vue`, with one component per section in `app/components` |
| Guide | `content/en/guide` and `content/id/guide` |
| Blog | `content/en/blog` and `content/id/blog` |
| Privacy and terms | `content/en` and `content/id`, `privacy.md` and `terms.md` |
| Feedback page | `app/pages/feedback.vue` |
| Interface texts | `i18n/locales` |
| Colours and type | `app/assets/css/tailwind.css` |
| Pictures | `public/img`, and `public/og` for sharing |

Built with Nuxt 4, Vue 3, Tailwind CSS 4, shadcn-vue, Nuxt Content and Nuxt i18n.

## Run it

You need Node 24 and pnpm.

```sh
cd site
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
internal link, anchor and picture, the robots file, and that both languages have the
same texts, guide pages and posts.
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
date: "2026-01-31"
tags: [disk]
---

The text, in Markdown.
```

`tags` are topics from the list in `content.config.ts`; their names are in `i18n/locales`. Add
`updated` when the text of a post really changed. `image` is optional and overrides the sharing picture. `lead: true` shows the post large
at the top of the list. Its drawing is in `app/components/BlogCover.vue`, under the post's
file name. `::short-answer`, `::file-rows`, `::memory-colours` and `::try-prune` put the
boxes of the other posts in the text. Posts are listed newest
first and join the sitemap by themselves. Write every post in both languages under
the same file name, because each page names the other language as its twin.

## Texts

Interface texts are in `i18n/locales/en.json` and `i18n/locales/id.json`, with the
same keys in both. Words people know in English (git, branch, commit, push, pull
request, worktree, cache, Trash) stay in English in the Indonesian text.

## Help out

Found a mistake in a text, or want to write a post? Open an issue or a pull request;
[CONTRIBUTING.md](../CONTRIBUTING.md) says how. The code is under the same
[MIT license](../LICENSE) as the app.
