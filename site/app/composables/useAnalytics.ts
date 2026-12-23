const KEY = 'analytics'

type Choice = 'yes' | 'no'
type GtagWindow = Window & { dataLayer?: unknown[], gtag?: (...input: unknown[]) => void } & Record<string, unknown>

/**
 * Google Analytics, only for visitors who allow it. Until then nothing is asked of Google and no
 * cookie is set. Without NUXT_PUBLIC_GTAG_ID the site never asks and never measures.
 */
export function useAnalytics() {
  const id = useRuntimeConfig().public.gtagId
  const isAsking = useState('analytics-asking', () => false)

  function load() {
    const page = window as unknown as GtagWindow
    page[`ga-disable-${id}`] = false
    if (page.gtag) return
    page.dataLayer = []
    // Google's script reads the arguments object itself, so an array would not do.
    page.gtag = function () {
      // eslint-disable-next-line prefer-rest-params
      page.dataLayer!.push(arguments)
    }
    page.gtag('js', new Date())
    page.gtag('config', id, { allow_google_signals: false, allow_ad_personalization_signals: false })
    const script = document.createElement('script')
    script.async = true
    script.src = `https://www.googletagmanager.com/gtag/js?id=${encodeURIComponent(id)}`
    document.head.append(script)
  }

  function forget() {
    (window as unknown as GtagWindow)[`ga-disable-${id}`] = true
    for (const cookie of document.cookie.split('; ')) {
      const name = cookie.split('=')[0]!
      if (!/^_ga(_|$)/.test(name)) continue
      // Google sets them on the widest domain it may, so every level is cleared.
      const parts = location.hostname.split('.')
      document.cookie = `${name}=; Max-Age=0; path=/`
      for (let at = 0; at < parts.length - 1; at++) document.cookie = `${name}=; Max-Age=0; path=/; domain=.${parts.slice(at).join('.')}`
    }
  }

  function start() {
    if (!id) return
    // A browser that keeps nothing gives no answer to read, so the question simply returns.
    let choice: string | null = null
    try { choice = localStorage.getItem(KEY) } catch { /* asked again */ }
    if (choice === 'yes') load()
    else if (choice !== 'no') isAsking.value = true
    document.addEventListener('click', countDownload)
  }

  function choose(choice: Choice) {
    try { localStorage.setItem(KEY, choice) } catch { /* holds for this visit */ }
    isAsking.value = false
    if (choice === 'yes') load()
    else forget()
  }

  return { isEnabled: !!id, isAsking, start, choose }
}

/** One event for every link to a file of a release, wherever it is on the page. */
function countDownload(event: MouseEvent) {
  const link = (event.target as Element | null)?.closest?.('a[href*="/releases/latest/download/"]') as HTMLAnchorElement | null
  if (link) (window as unknown as GtagWindow).gtag?.('event', 'download_app', { file: link.href.split('/').pop() })
}
