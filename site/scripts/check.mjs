/**
 * Checks the generated site in .output/public, with Node alone.
 *
 *   pnpm generate && pnpm check
 *
 * Set NUXT_APP_BASE_URL to check a build for another folder, such as /Prune/.
 */
import { readdirSync, readFileSync, statSync, existsSync } from 'node:fs'
import { join, dirname, resolve } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const out = resolve(here, '../.output/public')
const content = resolve(here, '../content')

const siteUrl = (process.env.NUXT_PUBLIC_SITE_URL || 'https://getprune.web.id').replace(/\/+$/, '')
let base = process.env.NUXT_APP_BASE_URL || '/'
if (!base.startsWith('/')) base = `/${base}`
if (!base.endsWith('/')) base += '/'

const problems = []
const fail = (file, message) => problems.push(`${file}: ${message}`)

function htmlFiles(dir) {
  const found = []
  for (const name of readdirSync(dir)) {
    const full = join(dir, name)
    if (statSync(full).isDirectory()) {
      if (name === '_nuxt') continue
      found.push(...htmlFiles(full))
    } else if (name.endsWith('.html')) {
      found.push(full)
    }
  }
  return found.sort()
}

// The address of a page, as the site writes it, turned into a file in the output.
function addressOf(rest) {
  if (rest === base.slice(0, -1)) return ''
  if (!rest.startsWith(base)) return null
  return rest.slice(base.length)
}

function isFile(path) {
  try {
    return statSync(join(out, path)).isFile()
  } catch {
    return false
  }
}

function fileFor(path) {
  if (path === '') return 'index.html'
  const clean = path.replace(/\/$/, '')
  const tries = path.endsWith('/') ? [`${clean}/index.html`] : [clean, `${clean}.html`, `${clean}/index.html`]
  return tries.find(one => isFile(one)) ?? null
}

function tags(html) {
  const list = []
  for (const match of html.matchAll(/<([a-zA-Z][\w-]*)((?:[^>"']|"[^"]*"|'[^']*')*)>/g)) {
    const attrs = {}
    for (const one of match[2].matchAll(/([\w:-]+)(?:\s*=\s*("[^"]*"|'[^']*'|[^\s>]+))?/g)) {
      const value = one[2] ? one[2].replace(/^["']|["']$/g, '') : ''
      attrs[one[1].toLowerCase()] = value
    }
    list.push({ name: match[1].toLowerCase(), attrs, raw: match[0] })
  }
  return list
}

function localPath(value) {
  if (!value) return null
  if (value.startsWith('#')) return null
  if (/^(mailto:|tel:|data:|javascript:)/i.test(value)) return null
  if (value.startsWith('//')) return { external: true }
  if (/^[a-z][a-z0-9+.-]*:/i.test(value)) {
    if (!value.startsWith(siteUrl)) return { external: true }
    return { internal: value.slice(siteUrl.length) || '/' }
  }
  if (value.startsWith('/')) return { internal: value }
  return null // A relative address would not follow the base, so none are written.
}

const images = (value) =>
  value.split(',').map(part => part.trim().split(/\s+/)[0]).filter(Boolean)

let pages = 0
let links = 0

for (const file of htmlFiles(out)) {
  const show = file.slice(out.length + 1)
  // 404.html is the host's fallback: an empty shell that the app fills in when
  // it is shown, so it has no head of its own to check.
  if (show === '200.html' || show === '404.html') continue
  pages += 1

  const html = readFileSync(file, 'utf8')
  const all = tags(html)
  const count = (list, word) => list.length === 1 || `${list.length} ${word}`

  const titles = all.filter(tag => tag.name === 'title')
  const headings = all.filter(tag => tag.name === 'h1')
  const descriptions = all.filter(tag => tag.name === 'meta' && tag.attrs.name === 'description')
  const canonicals = all.filter(tag => tag.name === 'link' && tag.attrs.rel === 'canonical')
  const shares = all.filter(tag => tag.name === 'meta' && tag.attrs.property === 'og:image')

  if (titles.length !== 1 || !html.includes('</title>')) fail(show, `needs one title, found ${count(titles, 'titles')}`)
  if (headings.length !== 1) fail(show, `needs one h1, found ${count(headings, 'h1')}`)
  if (descriptions.length !== 1 || !descriptions[0]?.attrs.content) fail(show, `needs one description, found ${count(descriptions, 'descriptions')}`)
  if (canonicals.length !== 1) fail(show, `needs one canonical, found ${count(canonicals, 'canonicals')}`)
  if (shares.length !== 1) fail(show, `needs one og:image, found ${count(shares, 'og:images')}`)
  else if (!isFile(addressOf(localPath(shares[0].attrs.content)?.internal ?? '') ?? '')) fail(show, `og:image is not there: ${shares[0].attrs.content}`)

  // Both languages of every page, and the address search engines fall back to.
  const alternates = all.filter(tag => tag.name === 'link' && tag.attrs.rel === 'alternate').map(tag => tag.attrs)
  for (const code of ['en', 'id', 'x-default']) {
    if (!alternates.some(one => one.hreflang === code)) fail(show, `has no hreflang ${code}`)
  }
  for (const one of alternates) {
    const where = localPath(one.href)
    if (!where?.internal) {
      fail(show, `hreflang ${one.hreflang} is not an address on this site: ${one.href}`)
      continue
    }
    const path = addressOf(where.internal)
    const target = path === null ? null : fileFor(path)
    if (path === null) fail(show, `hreflang ${one.hreflang} does not follow the base ${base}: ${one.href}`)
    else if (!target) fail(show, `hreflang ${one.hreflang} points at a page that is not there: ${one.href}`)
  }

  for (const tag of all) {
    // Links: every internal address, and the anchor it asks for.
    if (tag.name === 'a' && tag.attrs.href !== undefined) {
      const href = tag.attrs.href
      const where = localPath(href)
      if (!where) continue
      if (where.external) {
        if (!/^https:\/\//i.test(href)) fail(show, `links to a plain http address: ${href}`)
        continue
      }
      links += 1
      const [rest, fragment] = where.internal.split('#')
      const path = addressOf((rest || base).split('?')[0])
      if (path === null) {
        fail(show, `link does not follow the base ${base}: ${href}`)
        continue
      }
      const target = fileFor(path)
      if (!target) {
        fail(show, `links to something that is not there: ${href}`)
        continue
      }
      if (fragment) wantAnchor(show, href, join(out, target), fragment)
    }

    // Pictures and files a page loads: they must be here, from here.
    const loads = []
    if (['img', 'script', 'iframe', 'source', 'video', 'audio'].includes(tag.name)) {
      for (const name of ['src', 'poster']) if (tag.attrs[name]) loads.push(tag.attrs[name])
      if (tag.attrs.srcset) loads.push(...images(tag.attrs.srcset))
    }
    if (tag.name === 'link' && ['stylesheet', 'preload', 'modulepreload', 'icon', 'apple-touch-icon', 'manifest'].includes(tag.attrs.rel)) {
      if (tag.attrs.href) loads.push(tag.attrs.href)
    }
    if (tag.name === 'link' && tag.attrs.rel === 'alternate' && tag.attrs.hreflang) continue

    for (const value of loads) {
      const where = localPath(value)
      if (!where) continue
      if (where.external) {
        if (!/^https:\/\//i.test(value)) fail(show, `loads a plain http address: ${value}`)
        fail(show, `loads something from another server: ${value}`)
        continue
      }
      const [rest] = where.internal.split('#')
      const path = addressOf((rest || base).split('?')[0])
      if (path === null) {
        fail(show, `file does not follow the base ${base}: ${value}`)
        continue
      }
      const target = fileFor(path) ?? (isFile(path) ? path : null)
      if (!target) fail(show, `loads a file that is not there: ${value}`)
    }
  }
}

function wantAnchor(page, href, target, fragment) {
  const html = readFileSync(target, 'utf8')
  const name = decodeURIComponent(fragment).replace(/[.*+?^${}()|[\]\\]/g, '\\$&')
  if (!new RegExp(`\\s(id|name)="${name}"`).test(html)) fail(page, `anchor is not there: ${href}`)
}

// The two languages carry the same texts and the same pages.
function keys(value, prefix = '') {
  if (value && typeof value === 'object' && !Array.isArray(value)) {
    return Object.entries(value).flatMap(([key, one]) => keys(one, prefix ? `${prefix}.${key}` : key))
  }
  return [prefix]
}

const en = keys(JSON.parse(readFileSync(join(here, '../i18n/locales/en.json'), 'utf8')))
const id = keys(JSON.parse(readFileSync(join(here, '../i18n/locales/id.json'), 'utf8')))
for (const key of en) if (!id.includes(key)) fail('i18n/locales/id.json', `has no key ${key}`)
for (const key of id) if (!en.includes(key)) fail('i18n/locales/en.json', `has no key ${key}`)

const named = (lang, part) => readdirSync(join(content, lang, part)).filter(one => one.endsWith('.md')).sort()
for (const part of ['', 'guide', 'blog']) {
  const enPages = named('en', part)
  const idPages = named('id', part)
  for (const name of enPages) if (!idPages.includes(name)) fail(`content/id/${part}`, `has no ${name}`)
  for (const name of idPages) if (!enPages.includes(name)) fail(`content/en/${part}`, `has no ${name}`)
}

const robots = join(out, 'robots.txt')
if (!existsSync(robots)) fail('robots.txt', 'is missing')
else if (!/Sitemap:\s*https?:\/\/\S*sitemap_index\.xml/.test(readFileSync(robots, 'utf8'))) fail('robots.txt', 'does not point at the sitemap')
if (!existsSync(join(out, 'sitemap_index.xml'))) fail('sitemap_index.xml', 'is missing')

if (problems.length) {
  console.error(`${problems.length} problem${problems.length === 1 ? '' : 's'}:\n${problems.join('\n')}`)
  process.exit(1)
}
console.log(`${pages} pages and ${links} internal links checked, with the base ${base}. No problems.`)
