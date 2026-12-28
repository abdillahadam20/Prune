import { queryCollection } from '@nuxt/content/server'

// Served as /llms.txt: what Prune is and where its pages are, for assistants that look for such a file.
export default defineEventHandler(async (event) => {
  const config = useRuntimeConfig(event)
  const base = config.app.baseURL.endsWith('/') ? config.app.baseURL : config.app.baseURL + '/'
  const link = (page: { path: string, title: string, description: string }) =>
    `- [${page.title}](${new URL(base + page.path.replace(/^\/+/, ''), config.public.siteUrl)}): ${page.description}`

  const guide = await queryCollection(event, 'guide_en').order('order', 'ASC').all()
  const posts = await queryCollection(event, 'blog_en').order('date', 'DESC').all()

  setHeader(event, 'Content-Type', 'text/plain; charset=utf-8')
  return `# Prune

> Prune is a free, open source app for macOS 14 or later, Windows 10 or 11, and Linux (.deb and AppImage). It finds caches, unused apps, idle apps in memory and finished git worktrees, and deletes only what the user confirms.

The source code is at https://github.com/abdillahadam20/Prune. Every page is also there in Indonesian, under /id.

## Guide

${guide.map(link).join('\n')}

## Blog

${posts.map(link).join('\n')}
`
})
