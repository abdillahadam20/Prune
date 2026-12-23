import tailwindcss from '@tailwindcss/vite'

// The static host's folder, read before the app is built so prerendering follows it.
const env = (globalThis as { process?: { env?: Record<string, string | undefined> } }).process?.env
const baseURL = env?.NUXT_APP_BASE_URL || '/'

export default defineNuxtConfig({
  compatibilityDate: '2025-08-01',
  telemetry: false,

  modules: ['@nuxtjs/i18n', 'shadcn-nuxt'],

  css: ['~/assets/css/tailwind.css'],
  vite: { plugins: [tailwindcss()], ssr: { noExternal: ['reka-ui', '@lucide/vue', '@vueuse/core'] } },
  build: { transpile: ['reka-ui', '@lucide/vue', '@vueuse/core'] },
  shadcn: { prefix: '', componentDir: '@/components/ui' },

  runtimeConfig: {
    public: {
      // The one place the address lives. Override with NUXT_PUBLIC_SITE_URL.
      siteUrl: 'https://getprune.web.id',
    },
  },

  app: {
    // '/' on our own domain, '/Prune/' on a github.io address. Override with NUXT_APP_BASE_URL.
    baseURL,
    head: {
      charset: 'utf-8',
      viewport: 'width=device-width, initial-scale=1',
    },
  },

  i18n: {
    strategy: 'prefix_except_default',
    defaultLocale: 'en',
    // No redirect by browser language, and no cookie.
    detectBrowserLanguage: false,
    locales: [
      { code: 'en', language: 'en-US', file: 'en.json', name: 'English' },
      { code: 'id', language: 'id-ID', file: 'id.json', name: 'Indonesia' },
    ],
  },

  nitro: {
    prerender: {
      crawlLinks: true,
      failOnError: true,
      // The guide arrives in the next step; until then, its links are skipped.
      ignore: [/\/guide(?:\/|$)/],
    },
  },
})
