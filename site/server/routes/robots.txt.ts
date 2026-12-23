// Served as /robots.txt and prerendered with the rest of the site, so the
// sitemap address follows the domain and the /Prune/ folder.
export default defineEventHandler((event) => {
  const config = useRuntimeConfig(event)
  const base = config.app.baseURL.endsWith('/') ? config.app.baseURL : config.app.baseURL + '/'
  const sitemap = new URL(`${base}sitemap_index.xml`, config.public.siteUrl).toString()

  setHeader(event, 'Content-Type', 'text/plain; charset=utf-8')
  return `User-agent: *\nAllow: /\n\nSitemap: ${sitemap}\n`
})
