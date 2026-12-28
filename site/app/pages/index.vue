<script setup lang="ts">
import { macFile } from '@/data/downloads'

const { t } = useI18n()
const url = usePageUrl()

usePageSeo({
  title: t('meta.title'),
  description: t('meta.description'),
})

useJsonLd(() => ({
  '@context': 'https://schema.org',
  '@type': 'SoftwareApplication',
  name: 'Prune',
  description: t('meta.description'),
  operatingSystem: 'macOS 14 or later, Windows 10 or 11, Linux',
  applicationCategory: 'UtilitiesApplication',
  offers: { '@type': 'Offer', price: 0, priceCurrency: 'USD' },
  license: 'https://opensource.org/licenses/MIT',
  url: url.value,
  downloadUrl: macFile,
}))
</script>

<template>
  <div>
    <HeroSection />
    <div class="px-[clamp(8px,1.6vw,24px)]"><ScreenTabs /></div>
    <PromisesSection />
    <VideoSection />
    <InstallSection />
    <FaqSection />
    <div class="px-[clamp(8px,1.6vw,24px)]"><GetSection /></div>
  </div>
</template>
