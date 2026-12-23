<script setup lang="ts">
const { finalizePendingLocaleChange } = useI18n()

const page = (path: string) => path.replace(/^\/id(?=\/|$)/, '') || '/'

useRouter().beforeResolve(async (to, from) => {
  // The other language is the same page, so it stays where the reader is.
  if (to.path !== from.path && page(to.path) === page(from.path) && !to.hash) to.meta.scrollToTop = false
  // The language changes together with the page, not a moment before it.
  await finalizePendingLocaleChange()
})
</script>

<template>
  <NuxtLayout>
    <NuxtPage />
  </NuxtLayout>
  <AnalyticsQuestion />
</template>
