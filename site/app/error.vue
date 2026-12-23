<script setup lang="ts">
import type { NuxtError } from '#app'

const props = defineProps<{ error: NuxtError }>()
const { t } = useI18n()

usePageSeo({
  title: t('error.title'),
  description: t('error.description'),
  noindex: true,
})
</script>

<template>
  <NuxtLayout>
    <section class="wrap gone">
      <h1 class="big">{{ t('error.title') }}</h1>
      <p class="sub">{{ t('error.description') }}</p>
      <div class="actions">
        <button class="pill large" type="button" @click="clearError({ redirect: '/' })">{{ t('error.back') }}</button>
      </div>
      <p class="small">{{ props.error.statusCode }}</p>
    </section>
  </NuxtLayout>
</template>
