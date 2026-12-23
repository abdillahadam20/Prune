<script setup lang="ts">
import { Button } from '@/components/ui/button'

const { t } = useI18n()
const localePath = useLocalePath()
const guideInstall = computed(() => localePath('/guide/install'))

const card = 'flex min-w-0 flex-col rounded-3xl border border-border bg-white p-8'
const code = 'rounded-[5px] bg-muted px-1.5 py-0.5 font-mono text-[.9em] break-words'
const step = 'py-[3px] text-muted-foreground marker:font-semibold marker:text-primary'
</script>

<template>
  <section id="download" class="wrap pt-10">
    <h2 class="text-center text-[clamp(36px,5vw,64px)]">{{ t('install.title') }}</h2>
    <div class="mt-12 grid grid-cols-2 gap-5 max-md:grid-cols-1">
      <article :class="card">
        <h3 class="mb-3.5 text-[26px]">{{ t('install.app.title') }}</h3>
        <ol class="mb-7 list-decimal pl-[1.3em]">
          <li :class="step">{{ t('install.app.step1Before') }}<b class="text-foreground">{{ t('install.app.step1File') }}</b>{{ t('install.app.step1After') }}</li>
          <li :class="step">{{ t('install.app.step2') }}</li>
          <li :class="step">{{ t('install.app.step3') }}</li>
        </ol>
        <Button as-child size="pill-lg" class="mt-auto">
          <a class="text-primary-foreground no-underline" href="https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg">{{ t('install.app.download') }}</a>
        </Button>
      </article>

      <article :class="card">
        <h3 class="mb-3.5 text-[26px]">{{ t('install.brew.title') }}</h3>
        <p class="mb-5 text-muted-foreground">{{ t('install.brew.textBefore') }}<code :class="code">{{ t('install.brew.code') }}</code>{{ t('install.brew.textAfter') }}</p>
        <BrewCode class="mt-auto" />
      </article>
    </div>
    <p class="mt-[18px] text-center text-[14.5px] text-muted-foreground">
      {{ t('install.small.before') }}<NuxtLink :to="guideInstall">{{ t('install.small.link') }}</NuxtLink>{{ t('install.small.after') }}
    </p>
  </section>
</template>
