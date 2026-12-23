<script setup lang="ts">
const { t } = useI18n()
const localePath = useLocalePath()
const { isEnabled, isAsking } = useAnalytics()
</script>

<template>
  <footer class="wrap flex flex-wrap gap-x-7 gap-y-2.5 pt-9 pb-12 text-[15px] text-muted-foreground">
    <span class="mr-auto">{{ t('footer.license') }}</span>
    <NuxtLink class="text-muted-foreground no-underline hover:text-primary" :to="localePath('/guide')">{{ t('footer.guide') }}</NuxtLink>
    <a class="text-muted-foreground no-underline hover:text-primary" href="https://github.com/abdillahadam20/Prune">{{ t('footer.source') }}</a>
    <a class="text-muted-foreground no-underline hover:text-primary" href="https://github.com/abdillahadam20/Prune/issues">{{ t('footer.report') }}</a>
    <button v-if="isEnabled" type="button" class="cursor-pointer text-muted-foreground hover:text-primary" @click="isAsking = true">{{ t('footer.analytics') }}</button>
  </footer>
</template>
