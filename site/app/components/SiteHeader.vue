<script setup lang="ts">
const { t } = useI18n()
const localePath = useLocalePath()
const route = useRoute()

const mark = useAsset('/img/prune-mark.svg')
const home = computed(() => localePath('/'))
const onGuide = computed(() => route.path.startsWith(localePath('/guide')))
</script>

<template>
  <header class="nav">
    <div>
      <NuxtLink class="logo" :to="home"><img :src="mark" alt="">Prune</NuxtLink>
      <NuxtLink class="wide" :to="{ path: home, hash: '#screens' }">{{ t('nav.screens') }}</NuxtLink>
      <NuxtLink class="wide" :to="{ path: home, hash: '#safety' }">{{ t('nav.safety') }}</NuxtLink>
      <NuxtLink class="wide" :to="{ path: home, hash: '#questions' }">{{ t('nav.questions') }}</NuxtLink>
      <NuxtLink :to="localePath('/guide')" :aria-current="onGuide ? 'page' : undefined">{{ t('nav.guide') }}</NuxtLink>
      <a class="wide" href="https://github.com/abdillahadam20/Prune">{{ t('nav.github') }}</a>
      <NuxtLink class="pill" :to="{ path: home, hash: '#download' }">{{ t('nav.download') }}</NuxtLink>
    </div>
  </header>
</template>
