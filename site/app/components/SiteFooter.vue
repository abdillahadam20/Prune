<script setup lang="ts">
const { t, locale } = useI18n()
const localePath = useLocalePath()
const switchLocalePath = useSwitchLocalePath()

const other = computed(() => (locale.value === 'en' ? 'id' : 'en'))
const otherPath = computed(() => switchLocalePath(other.value) || localePath('/'))
</script>

<template>
  <footer class="wrap foot">
    <span>{{ t('footer.license') }}</span>
    <NuxtLink :to="localePath('/guide')">{{ t('footer.guide') }}</NuxtLink>
    <a href="https://github.com/abdillahadam20/Prune">{{ t('footer.source') }}</a>
    <a href="https://github.com/abdillahadam20/Prune/issues">{{ t('footer.report') }}</a>
    <span class="lang">{{ t('lang.current') }} / <NuxtLink :to="otherPath">{{ t('lang.other') }}</NuxtLink></span>
  </footer>
</template>
