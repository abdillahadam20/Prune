import tailwindcss from '@tailwindcss/vite'

// The static host's folder, read before the app is built so prerendering follows it.
const env = (globalThis as { process?: { env?: Record<string, string | undefined> } }).process?.env
const baseURL = env?.NUXT_APP_BASE_URL || '/'
// The address, in one place. Override with NUXT_PUBLIC_SITE_URL.
const siteUrl = env?.NUXT_PUBLIC_SITE_URL || 'https://getprune.web.id'

// Runs before anything is drawn, so the new year's dress (27 December to 5 January) is there from the first moment.
const newYear = `(function(){var d=new Date(),m=d.getMonth(),n=d.getDate(),r=document.documentElement;if(m===11&&n>26||m===0&&n<6){r.dataset.newYear='';r.style.setProperty('--new-year','"'+(d.getFullYear()+(m===11?1:0))+'"')}})()`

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

  app: {
    // '/' on our own domain, '/Prune/' on a github.io address. Override with NUXT_APP_BASE_URL.
    baseURL,
    head: {
      charset: 'utf-8',
      viewport: 'width=device-width, initial-scale=1',
      script: [{ innerHTML: newYear, tagPosition: 'head' }],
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
      // The language menu is closed in the page's HTML, so /id is named here.
      routes: ['/id', '/robots.txt', '/llms.txt'],
    },
  },
})
