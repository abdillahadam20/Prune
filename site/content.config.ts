import { defineCollection, defineContentConfig, z } from '@nuxt/content'

// One page of the guide. `order` puts the start page first, then the topics.
const guide = {
  type: 'page' as const,
  schema: z.object({
    title: z.string(),
    description: z.string(),
    order: z.number(),
    section: z.enum(['Start', 'Screens', 'More']),
  }),
}

// One blog post. `image` is optional; the sharing picture is used when it is missing.
// `lead` shows the post large at the top of the list.
const blog = {
  type: 'page' as const,
  schema: z.object({
    title: z.string(),
    description: z.string(),
    date: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use a date such as 2026-01-31, in quotes.'),
    // Only when the text changed, not for a typo.
    updated: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use a date such as 2026-01-31, in quotes.').optional(),
    image: z.string().optional(),
    tags: z.array(z.enum(['disk', 'memory', 'apps', 'developer', 'prune'])),
    lead: z.boolean().optional(),
  }),
}

// Privacy, Terms and What's new.
const legal = {
  type: 'page' as const,
  schema: z.object({
    title: z.string(),
    description: z.string(),
    updated: z.string().regex(/^\d{4}-\d{2}-\d{2}$/, 'Use a date such as 2026-01-31, in quotes.'),
  }),
}

export default defineContentConfig({
  collections: {
    guide_en: defineCollection({ ...guide, source: { include: 'en/guide/**/*.md', prefix: '/guide' } }),
    guide_id: defineCollection({ ...guide, source: { include: 'id/guide/**/*.md', prefix: '/guide' } }),
    blog_en: defineCollection({ ...blog, source: { include: 'en/blog/**/*.md', prefix: '/blog' } }),
    blog_id: defineCollection({ ...blog, source: { include: 'id/blog/**/*.md', prefix: '/blog' } }),
    legal_en: defineCollection({ ...legal, source: { include: 'en/*.md', prefix: '/' } }),
    legal_id: defineCollection({ ...legal, source: { include: 'id/*.md', prefix: '/' } }),
  },
})
