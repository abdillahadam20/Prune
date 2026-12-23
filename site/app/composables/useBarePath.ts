const DEFAULT_LOCALE = 'en'

/**
 * The page's address without its language prefix, so /id/guide/git and
 * /guide/git are the same page. Used for links, hreflang and content lookups.
 */
export function useBarePath() {
  const route = useRoute()
  const { locales } = useI18n()

  const codes = computed(() =>
    (locales.value as unknown as Array<string | { code: string }>).map(one => (typeof one === 'string' ? one : one.code)),
  )

  return computed(() => {
    const path = route.path || '/'
    for (const code of codes.value) {
      if (code === DEFAULT_LOCALE) continue
      if (path === `/${code}`) return '/'
      if (path.startsWith(`/${code}/`)) return path.slice(code.length + 1)
    }
    return path
  })
}
