import tailwindcss from '@tailwindcss/vite'

// The static host's folder, read before the app is built so prerendering follows it.
const env = (globalThis as { process?: { env?: Record<string, string | undefined> } }).process?.env
const baseURL = env?.NUXT_APP_BASE_URL || '/'
// The address, in one place. Override with NUXT_PUBLIC_SITE_URL.
const siteUrl = env?.NUXT_PUBLIC_SITE_URL || 'https://getprune.web.id'

export default defineNuxtConfig({
  compatibilityDate: '2025-08-01',
  telemetry: false,

  // Pages fade into each other. Nuxt leaves it out for people who prefer less motion.
  experimental: { viewTransition: true },

  modules: ['@nuxtjs/i18n', 'shadcn-nuxt', '@nuxt/content', '@nuxtjs/sitemap'],

  css: ['~/assets/css/tailwind.css'],
  vite: { plugins: [tailwindcss()], ssr: { noExternal: ['reka-ui', '@lucide/vue', '@vueuse/core'] } },
  build: { transpile: ['reka-ui', '@lucide/vue', '@vueuse/core'] },
  shadcn: { prefix: '', componentDir: '@/components/ui' },

  runtimeConfig: {
    public: {
      siteUrl,
      // Google Analytics, for example G-XXXXXXXXXX. Override with NUXT_PUBLIC_GTAG_ID; empty means no analytics.
      gtagId: '',
    },
  },

  content: {
    // Node's own SQLite, so no extra package is needed.
    experimental: { sqliteConnector: 'native' },
  },

  site: { url: siteUrl },

  sitemap: {
    // Both languages are in the sitemap. The blog has no posts yet, so its list
    // page stays out. Delete this line with the first post: the articles, and the
    // list page after that, join by themselves.
    exclude: ['/blog'],
  },

  app: {
    // '/' on our own domain, '/Prune/' on a github.io address. Override with NUXT_APP_BASE_URL.
    baseURL,
    head: {
      charset: 'utf-8',
      viewport: 'width=device-width, initial-scale=1',
      // Without JavaScript nothing can be opened, so everything is shown.
      noscript: [{ innerHTML: '<style>[data-slot=accordion-content],[data-slot=tabs-content]{display:block!important}</style>' }],
    },
  },

  i18n: {
    strategy: 'prefix_except_default',
    defaultLocale: 'en',
    // No redirect by browser language, and no cookie.
    detectBrowserLanguage: false,
    // The old page keeps its language until the new one is there. app.vue finishes it.
    skipSettingLocaleOnNavigate: true,
    locales: [
      { code: 'en', language: 'en-US', file: 'en.json', name: 'English' },
      { code: 'id', language: 'id-ID', file: 'id.json', name: 'Indonesia' },
    ],
  },

  nitro: {
    prerender: {
      crawlLinks: true,
      failOnError: true,
      // /guide is guide.html, so the host answers without a redirect to /guide/.
      autoSubfolderIndex: false,
      routes: ['/robots.txt'],
    },
  },
})
