<script setup lang="ts">
import { ArrowRight, Download } from '@lucide/vue'
import { Button } from '@/components/ui/button'
import { appImageFile, debFile, macFile, windowsFile } from '@/data/downloads'

const { t } = useI18n()
const localePath = useLocalePath()
const icon = useAsset('/img/prune-icon.svg')
const guideWindows = computed(() => localePath('/guide/windows'))
const guideLinux = computed(() => localePath('/guide/linux'))
const guideInstall = computed(() => localePath('/guide/install'))

const step = 'min-w-0 md:border-l md:border-border md:first:border-l-0 max-md:border-t max-md:border-border max-md:first:border-t-0'
const picture = 'bg-dots grid h-[190px] place-items-center border-b border-border bg-background px-6'
const words = 'px-7 pt-6 pb-8 max-sm:px-5'
const title = 'mb-1.5 text-[22px]'
const code = 'rounded-[5px] bg-muted px-1.5 py-0.5 font-mono text-[.9em]'
</script>

<template>
  <section id="download" class="wrap pt-10">
    <h2 class="text-center text-[clamp(36px,5vw,64px)]">{{ t('install.title') }}</h2>
    <p class="mx-auto mt-4 max-w-[36em] text-center text-muted-foreground">{{ t('install.sub') }}</p>

    <div class="mt-11 overflow-hidden rounded-3xl border border-border bg-white">
      <ol class="m-0 grid list-none grid-cols-3 p-0 max-md:grid-cols-1">
        <li :class="step">
          <div :class="picture">
            <Button as-child size="pill-lg">
              <a class="text-primary-foreground no-underline" :href="macFile"><Download class="size-5" aria-hidden="true" />{{ t('install.get.button') }}</a>
            </Button>
          </div>
          <div :class="words">
            <h3 :class="title"><span class="mr-2 text-primary">1</span>{{ t('install.get.title') }}</h3>
            <p class="text-muted-foreground">{{ t('install.get.text') }}</p>
          </div>
        </li>

        <li :class="step">
          <div :class="picture" aria-hidden="true">
            <div class="flex items-center gap-5">
              <span class="grid justify-items-center gap-2 text-[13px]"><img :src="icon" alt="" class="size-[72px] rounded-[17px] shadow-md">Prune</span>
              <ArrowRight class="mb-6 size-6 text-primary" />
              <span class="grid justify-items-center gap-2 text-[13px]">
                <svg viewBox="0 0 72 72" class="size-[72px]">
                  <path class="fill-sky" d="M6 18a6 6 0 0 1 6-6h15l7 7h26a6 6 0 0 1 6 6v9H6Z" opacity=".75" />
                  <rect class="fill-sky" x="6" y="25" width="60" height="36" rx="6" />
                  <path d="m29 52 7-17 7 17M31.500 46.500h9" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" />
                </svg>
                Applications
              </span>
            </div>
          </div>
          <div :class="words">
            <h3 :class="title"><span class="mr-2 text-primary">2</span>{{ t('install.move.title') }}</h3>
            <p class="text-muted-foreground">{{ t('install.move.text') }}</p>
          </div>
        </li>

        <li :class="step">
          <div :class="picture" aria-hidden="true">
            <div class="w-full max-w-[290px] rounded-xl border border-border bg-white p-4 text-[13.5px] leading-snug shadow-sm">
              <p>{{ t('install.allow.system') }}</p>
              <p class="mt-3 text-right"><span class="inline-block rounded-md bg-secondary px-3 py-1 font-medium outline-2 outline-offset-2 outline-bud">{{ t('install.allow.button') }}</span></p>
            </div>
          </div>
          <div :class="words">
            <h3 :class="title"><span class="mr-2 text-primary">3</span>{{ t('install.allow.title') }}</h3>
            <p class="text-muted-foreground">{{ t('install.allow.text') }} <NuxtLink :to="guideInstall">{{ t('install.allow.link') }}</NuxtLink></p>
          </div>
        </li>
      </ol>

      <div id="homebrew" class="grid grid-cols-2 items-center gap-x-10 gap-y-5 border-t border-border p-7 max-md:grid-cols-1 max-sm:p-5">
        <div>
          <h3 :class="title" class="flex items-center gap-2.5"><SystemMark system="homebrew" class="size-6" />{{ t('install.brew.title') }}</h3>
          <p class="text-muted-foreground">{{ t('install.brew.textBefore') }}<code :class="code">{{ t('install.brew.code') }}</code>{{ t('install.brew.textAfter') }}</p>
        </div>
        <BrewCode />
      </div>

      <div id="windows" class="grid grid-cols-2 items-center gap-x-10 gap-y-5 border-t border-border p-7 max-md:grid-cols-1 max-sm:p-5">
        <div>
          <h3 :class="title" class="flex items-center gap-2.5"><SystemMark system="windows" class="size-6 text-sky" />{{ t('install.windows.title') }}</h3>
          <p class="text-muted-foreground">{{ t('install.windows.text') }} <NuxtLink :to="guideWindows">{{ t('install.windows.link') }}</NuxtLink></p>
        </div>
        <Button as-child size="pill-lg" variant="secondary" class="justify-self-start md:justify-self-end">
          <a class="no-underline" :href="windowsFile"><Download class="size-5" aria-hidden="true" />{{ t('install.windows.button') }}</a>
        </Button>
      </div>

      <div id="linux" class="grid grid-cols-2 items-center gap-x-10 gap-y-5 border-t border-border p-7 max-md:grid-cols-1 max-sm:p-5">
        <div>
          <h3 :class="title" class="flex items-center gap-2.5"><SystemMark system="linux" class="size-6" />{{ t('install.linux.title') }}</h3>
          <p class="text-muted-foreground">{{ t('install.linux.text') }} <NuxtLink :to="guideLinux">{{ t('install.linux.link') }}</NuxtLink></p>
        </div>
        <div class="flex flex-wrap gap-3 md:justify-end">
          <Button as-child size="pill-lg" variant="secondary">
            <a class="no-underline" :href="debFile"><Download class="size-5" aria-hidden="true" />{{ t('install.linux.deb') }}</a>
          </Button>
          <Button as-child size="pill-lg" variant="secondary">
            <a class="no-underline" :href="appImageFile"><Download class="size-5" aria-hidden="true" />{{ t('install.linux.appImage') }}</a>
          </Button>
        </div>
      </div>
    </div>
  </section>
</template>
