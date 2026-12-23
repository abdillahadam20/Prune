type SeoOptions = {
  title: string
  description: string
  /** Path under public/, such as /og/id.png. Defaults to the picture of the language. */
  image?: string
  type?: 'website' | 'article'
  /** Keeps a page out of search engines, for example a page that does not exist. */
  noindex?: boolean
}

const DEFAULT_LOCALE = 'en'

/**
 * Title, description, canonical, hreflang, sharing tags and the favicon,
 * for one page in one language.
 */
export function usePageSeo({ title, description, image, type = 'website', noindex = false }: SeoOptions) {
  const route = useRoute()
  const { locale, locales } = useI18n()
  const config = useRuntimeConfig()
  const base = config.app.baseURL.endsWith('/') ? config.app.baseURL : config.app.baseURL + '/'
  const absolute = (path: string) => new URL(base + path.replace(/^\/+/, ''), config.public.siteUrl).toString()

  const codes = computed(() =>
    (locales.value as unknown as Array<string | { code: string }>).map(one => (typeof one === 'string' ? one : one.code)),
  )

  // The page without its language prefix, so both languages point at the same page.
  const bare = computed(() => {
    const path = route.path || '/'
    for (const code of codes.value) {
      if (code === DEFAULT_LOCALE) continue
      if (path === `/${code}`) return '/'
      if (path.startsWith(`/${code}/`)) return path.slice(code.length + 1)
    }
    return path
  })

  const pathIn = (code: string) => {
    const rest = bare.value === '/' ? '' : bare.value
    return code === DEFAULT_LOCALE ? rest || '/' : `/${code}${rest}`
  }

  const canonical = computed(() => absolute(pathIn(locale.value)))
  const ogLocale = (code: string) => (code === 'id' ? 'id_ID' : 'en_US')
  const other = computed(() => codes.value.find(code => code !== locale.value) ?? DEFAULT_LOCALE)
  const picture = computed(() => absolute(image ?? `/og/${locale.value}.png`))

  useHead({
    title,
    htmlAttrs: { lang: locale.value },
    link: [
      { rel: 'canonical', href: canonical.value },
      ...codes.value.map(code => ({ rel: 'alternate' as const, hreflang: code, href: absolute(pathIn(code)) })),
      { rel: 'alternate', hreflang: 'x-default', href: absolute(pathIn(DEFAULT_LOCALE)) },
      { rel: 'icon', type: 'image/svg+xml', href: absolute('/img/prune-icon.svg') },
    ],
    meta: [
      ...(noindex ? [{ name: 'robots', content: 'noindex' }] : []),
      { name: 'description', content: description },
      { property: 'og:title', content: title },
      { property: 'og:description', content: description },
      { property: 'og:url', content: canonical.value },
      { property: 'og:type', content: type },
      { property: 'og:site_name', content: 'Prune' },
      { property: 'og:locale', content: ogLocale(locale.value) },
      { property: 'og:locale:alternate', content: ogLocale(other.value) },
      { property: 'og:image', content: picture.value },
      { property: 'og:image:width', content: '1200' },
      { property: 'og:image:height', content: '630' },
      { property: 'og:image:alt', content: title },
      { name: 'twitter:card', content: 'summary_large_image' },
      { name: 'twitter:title', content: title },
      { name: 'twitter:description', content: description },
      { name: 'twitter:image', content: picture.value },
    ],
  })
}
