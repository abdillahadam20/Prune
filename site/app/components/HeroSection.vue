<script setup lang="ts">
import { Button } from '@/components/ui/button'

const { t } = useI18n()
const localePath = useLocalePath()

const icon = useAsset('/img/prune-icon.svg')
const guide = computed(() => localePath('/guide'))

const ready = ['mac', 'windows'] as const
// Linux waits, and says so in words, not only in a lighter colour.
const waiting = ['linux'] as const
const mark = 'size-[15px] opacity-60'
</script>

<template>
  <section class="bg-dots -mt-[72px] pt-[142px] pb-[72px] text-center">
    <div class="wrap">
      <img
        :src="icon"
        alt=""
        width="108"
        height="108"
        class="mx-auto mb-[18px] w-[108px] drop-shadow-[0_10px_14px_color-mix(in_srgb,var(--foreground)_20%,transparent)]"
      >
      <h1 class="text-[clamp(44px,7vw,92px)]">{{ t('hero.line1') }}<br>{{ t('hero.line2') }}</h1>
      <p class="mx-auto mt-5 max-w-[33em] text-[clamp(18px,1.7vw,21px)] text-balance text-muted-foreground">{{ t('hero.sub') }}</p>
      <BrewCode class="mx-auto mt-[34px] max-w-[540px]" />
      <div class="mt-4 flex flex-wrap items-center justify-center gap-3">
        <DownloadButton />
        <Button as-child variant="secondary" size="pill-lg">
          <NuxtLink class="no-underline" :to="guide">{{ t('hero.guide') }}</NuxtLink>
        </Button>
      </div>
      <p class="mt-[18px] text-[14.5px] text-muted-foreground">{{ t('hero.small') }}<DownloadCount /></p>
      <ul class="mt-3 flex flex-wrap items-center justify-center gap-x-5 gap-y-1.5 text-[13.5px] text-muted-foreground">
        <li v-for="system in ready" :key="system" class="flex items-center gap-1.5">
          <SystemMark :system="system" class="size-[15px] fill-current" />
          {{ t(system === 'mac' ? 'download.macName' : 'download.windows') }}
        </li>
        <li v-for="system in waiting" :key="system" class="flex items-center gap-1.5">
          <SystemMark :system="system" :class="mark" />
          <span>{{ t(`download.${system}`) }}, {{ t('download.notYetShort') }}</span>
        </li>
      </ul>
    </div>

    <HeroDemo />
    <p class="mt-[18px] px-gutter text-[14.5px] text-muted-foreground">{{ t('demo.hint') }}</p>
  </section>
</template>
