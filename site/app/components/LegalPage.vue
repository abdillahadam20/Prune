<script setup lang="ts">
/** Privacy, Terms and What's new: one text per language, with the day it last changed. */
const { locale, t } = useI18n()
const bare = useBarePath()

const { data: text } = await useAsyncData(`legal-${locale.value}-${bare.value}`, () => legalPage(locale.value, bare.value))
if (!text.value) throw createError({ statusCode: 404, statusMessage: 'Not found', fatal: true })

usePageSeo({ title: `${text.value.title} | Prune`, description: text.value.description })
</script>

<template>
  <article v-if="text" class="wrap pt-[72px] pb-[110px]">
    <div class="max-w-[780px]">
      <h1 class="text-[clamp(38px,5vw,62px)]">{{ text.title }}</h1>
      <p class="mt-3 text-[15px] text-muted-foreground">{{ t('footer.updated') }} <time :datetime="text.updated">{{ formatDate(text.updated, locale) }}</time></p>
      <div class="doc mt-9"><ContentRenderer :value="text" /></div>
    </div>
  </article>
</template>
