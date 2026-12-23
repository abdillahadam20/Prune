<script setup lang="ts">
const { t, locale } = useI18n()
const localePath = useLocalePath()
const switchLocalePath = useSwitchLocalePath()

const other = computed(() => (locale.value === 'en' ? 'id' : 'en'))
const otherPath = computed(() => switchLocalePath(other.value) || localePath('/'))
</script>

<template>
  <footer class="wrap flex flex-wrap gap-x-7 gap-y-2.5 pt-9 pb-12 text-[15px] text-muted-foreground">
    <span class="mr-auto">{{ t('footer.license') }}</span>
    <NuxtLink class="text-muted-foreground no-underline hover:text-primary" :to="localePath('/guide')">{{ t('footer.guide') }}</NuxtLink>
    <a class="text-muted-foreground no-underline hover:text-primary" href="https://github.com/abdillahadam20/Prune">{{ t('footer.source') }}</a>
    <a class="text-muted-foreground no-underline hover:text-primary" href="https://github.com/abdillahadam20/Prune/issues">{{ t('footer.report') }}</a>
    <span class="inline-flex items-center gap-1.5">
      {{ t('lang.current') }} /
      <NuxtLink class="text-muted-foreground no-underline hover:text-foreground" :to="otherPath">{{ t('lang.other') }}</NuxtLink>
    </span>
  </footer>
</template>
