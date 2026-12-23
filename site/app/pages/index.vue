<script setup lang="ts">
const { t } = useI18n()
const url = usePageUrl()
const download = 'https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg'

usePageSeo({
  title: t('meta.title'),
  description: t('meta.description'),
})

useJsonLd(() => ({
  '@context': 'https://schema.org',
  '@type': 'SoftwareApplication',
  name: 'Prune',
  description: t('meta.description'),
  operatingSystem: 'macOS 14 or later',
  applicationCategory: 'UtilitiesApplication',
  offers: { '@type': 'Offer', price: 0, priceCurrency: 'USD' },
  license: 'https://opensource.org/licenses/MIT',
  url: url.value,
  downloadUrl: download,
}))
</script>

<template>
  <div>
    <HeroSection />
    <div class="px-[clamp(8px,1.6vw,24px)]"><ScreenTabs /></div>
    <PromisesSection />
    <InstallSection />
    <FaqSection />
    <div class="px-[clamp(8px,1.6vw,24px)]"><GetSection /></div>
  </div>
</template>
