<script setup lang="ts">
const { locale } = useI18n()

const { data: page } = await useAsyncData(`guide-index-${locale.value}`, () => guidePage(locale.value, '/guide'))
if (!page.value) throw createError({ statusCode: 404, statusMessage: 'Not found', fatal: true })

useGuideSeo({ title: page.value.title, description: page.value.description, path: '/guide' })
</script>

<template>
  <GuidePage v-if="page" :title="page.title" path="/guide">
    <ContentRenderer :value="page" />
  </GuidePage>
</template>
