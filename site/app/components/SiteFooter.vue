<script setup lang="ts">
import { Coffee, Heart } from '@lucide/vue'

const { t, locale } = useI18n()
const localePath = useLocalePath()
const { isEnabled, isAsking } = useAnalytics()
const mark = useAsset('/img/prune-mark.svg')

const REPO = 'https://github.com/abdillahadam20/Prune'
const groups = computed(() => [
  { title: 'Prune', links: [
    { text: t('nav.download'), to: `${localePath('/')}#download` },
    { text: t('nav.guide'), to: localePath('/guide') },
    { text: t('nav.blog'), to: localePath('/blog') },
    { text: t('footer.releases'), to: localePath('/changelog') },
  ] },
  { title: t('footer.project'), links: [
    { text: t('footer.source'), href: REPO },
    { text: t('footer.contribute'), href: `${REPO}/blob/main/CONTRIBUTING.md` },
    { text: t('footer.feedback'), to: localePath('/feedback') },
  ] },
  { title: t('footer.legal'), links: [
    { text: t('footer.privacy'), to: localePath('/privacy') },
    { text: t('footer.terms'), to: localePath('/terms') },
    { text: t('footer.license'), href: `${REPO}/blob/main/LICENSE` },
  ] },
])
// Saweria is for people in Indonesia, so it comes first there and last elsewhere.
const support = computed(() => {
  const ways = [
    { text: 'GitHub Sponsors', href: 'https://github.com/sponsors/abdillahadam20', icon: Heart },
    { text: 'Saweria', href: 'https://saweria.co/adamabdillah20', icon: Coffee },
  ]
  return locale.value === 'id' ? ways.reverse() : ways
})
const link = 'text-foreground no-underline hover:text-primary'
</script>

<template>
  <footer class="mt-12 border-t border-border">
    <div class="wrap pt-14 pb-10 text-[15.5px]">
      <div class="grid gap-x-10 gap-y-11 md:grid-cols-[minmax(0,1.5fr)_minmax(0,2fr)]">
        <div class="flex items-start gap-4">
          <span class="grid size-[52px] shrink-0 place-items-center rounded-[13px] bg-secondary"><img :src="mark" class="h-8 w-auto" alt=""></span>
          <div>
            <p class="text-[19px] font-semibold">Prune</p>
            <p class="mt-0.5 text-muted-foreground">{{ t('footer.madeBy') }} <a :href="MAKER.url">{{ MAKER.name }}</a></p>
            <p class="mt-6">{{ t('footer.support') }}</p>
            <ul class="mt-3 flex flex-wrap gap-2.5">
              <li v-for="way in support" :key="way.text">
                <a class="inline-flex min-h-11 items-center gap-2 rounded-full border border-border px-4 font-medium text-foreground no-underline hover:border-primary hover:text-primary" :href="way.href"><component :is="way.icon" class="size-[18px] text-primary" aria-hidden="true" />{{ way.text }}</a>
              </li>
            </ul>
          </div>
        </div>
        <nav class="grid grid-cols-2 gap-x-8 gap-y-9 sm:grid-cols-3" :aria-label="t('footer.label')">
          <div v-for="group in groups" :key="group.title">
            <h2 class="text-[15px] font-semibold tracking-normal text-muted-foreground">{{ group.title }}</h2>
            <ul class="mt-3.5 space-y-2.5">
              <li v-for="one in group.links" :key="one.text">
                <NuxtLink v-if="'to' in one" :class="link" :to="one.to">{{ one.text }}</NuxtLink>
                <a v-else :class="link" :href="one.href">{{ one.text }}</a>
              </li>
              <li v-if="isEnabled && group.title === t('footer.legal')"><button type="button" class="cursor-pointer text-left" :class="link" @click="isAsking = true">{{ t('footer.analytics') }}</button></li>
            </ul>
          </div>
        </nav>
      </div>
      <p class="mt-12 text-[14.5px] text-muted-foreground">{{ t('footer.note') }}</p>
    </div>
  </footer>
</template>
