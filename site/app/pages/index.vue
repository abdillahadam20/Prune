<script setup lang="ts">
const { t } = useI18n()

usePageSeo({
  title: t('meta.title'),
  description: t('meta.description'),
})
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
