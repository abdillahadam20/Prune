<script setup lang="ts">
const { locale } = useI18n()
const bare = useBarePath()

const { data: page } = await useAsyncData(`guide-${locale.value}-${bare.value}`, () => guidePage(locale.value, bare.value))
if (!page.value) throw createError({ statusCode: 404, statusMessage: 'Not found', fatal: true })

useGuideSeo({ title: page.value.title, description: page.value.description, path: bare.value })
</script>

<template>
  <GuidePage v-if="page" :title="page.title" :path="bare">
    <ContentRenderer :value="page" />
  </GuidePage>
</template>
