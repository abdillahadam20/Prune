<script setup lang="ts">
import type { NuxtError } from '#app'
import { Button } from '@/components/ui/button'

const props = defineProps<{ error: NuxtError }>()
const { t } = useI18n()
const localePath = useLocalePath()

usePageSeo({
  title: t('error.title'),
  description: t('error.description'),
  noindex: true,
})
</script>

<template>
  <NuxtLayout>
    <section class="wrap pt-[170px] pb-[180px] text-center">
      <h1 class="text-[clamp(36px,5vw,64px)]">{{ t('error.title') }}</h1>
      <p class="mx-auto mt-5 mb-2 max-w-[33em] text-[clamp(18px,1.7vw,21px)] text-muted-foreground">{{ t('error.description') }}</p>
      <div class="mt-[34px] flex flex-wrap justify-center gap-3">
        <Button type="button" size="pill-lg" @click="clearError({ redirect: localePath('/') })">{{ t('error.back') }}</Button>
      </div>
      <p class="mt-[18px] text-[14.5px] text-muted-foreground">{{ props.error.statusCode }}</p>
    </section>
  </NuxtLayout>
</template>
