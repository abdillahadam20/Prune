<script setup lang="ts">
import { releasesApi } from '@/data/downloads'

/** How often GitHub handed out a file of any release. Asked in the browser, so it is never older than the page. */
const { t, locale } = useI18n()
const count = useState<number | null>('downloads', () => null)

onMounted(async () => {
  if (count.value !== null) return
  try {
    const answer = await fetch(releasesApi, { headers: { Accept: 'application/vnd.github+json' } })
    if (!answer.ok) return
    const releases = await answer.json() as { assets: { download_count: number }[] }[]
    count.value = releases.flatMap(release => release.assets).reduce((sum, file) => sum + file.download_count, 0)
  }
  catch { /* Without an answer the page says nothing about it. */ }
})
</script>

<template>
  <span v-if="count">. {{ t('hero.downloads', { count: count.toLocaleString(locale) }) }}</span>
</template>
