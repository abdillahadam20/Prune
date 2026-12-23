/**
 * The absolute address of the page you are on, in its own language.
 * With '/Prune/' it includes that folder, and it always uses the real domain.
 */
export function usePageUrl() {
  const { locale } = useI18n()
  const bare = useBarePath()
  const config = useRuntimeConfig()
  const base = config.app.baseURL.endsWith('/') ? config.app.baseURL : config.app.baseURL + '/'

  return computed(() => {
    const path = bare.value === '/' ? '' : bare.value
    const inLanguage = locale.value === 'en' ? path || '/' : `/${locale.value}${path}`
    return new URL(base + inLanguage.replace(/^\/+/, ''), config.public.siteUrl).toString()
  })
}
