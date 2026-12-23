<script setup lang="ts">
import { Button } from '@/components/ui/button'

const { t } = useI18n()
const localePath = useLocalePath()
const icon = useAsset('/img/prune-icon.svg')
const download = computed(() => ({ path: localePath('/'), hash: '#download' }))
const shadow = 'mx-auto mb-[18px] w-[108px] drop-shadow-[0_10px_14px_color-mix(in_srgb,var(--foreground)_20%,transparent)]'
</script>

<template>
  <section class="mx-auto max-w-[1344px] rounded-[32px] bg-deep bg-dots-deep px-gutter py-[88px] text-center text-white max-sm:rounded-3xl max-sm:py-16">
    <img :src="icon" alt="" width="108" height="108" :class="shadow">
    <h2 class="text-[clamp(36px,5vw,64px)]">{{ t('get.title') }}</h2>
    <p class="mx-auto mt-5 max-w-[33em] text-[clamp(18px,1.7vw,21px)] text-balance text-deep-dim">{{ t('get.sub') }}</p>
    <div class="mt-[34px] flex flex-wrap justify-center gap-3">
      <Button as-child size="pill-lg" class="bg-white text-deep hover:bg-accent hover:text-deep">
        <NuxtLink class="no-underline" :to="download">{{ t('get.download') }}</NuxtLink>
      </Button>
      <Button as-child variant="secondary" size="pill-lg" class="bg-deep-quiet text-white hover:bg-deep-quiet-hover">
        <a class="no-underline" href="https://github.com/abdillahadam20/Prune">{{ t('get.source') }}</a>
      </Button>
    </div>
    <p class="mt-[18px] text-[14.5px] text-deep-dim">{{ t('get.small') }}</p>
  </section>
</template>
