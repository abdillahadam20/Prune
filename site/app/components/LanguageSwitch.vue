<script setup lang="ts">
// Both languages side by side, the current one raised, like the switch in the app.
const { t, locale, locales } = useI18n()
const localePath = useLocalePath()
const switchLocalePath = useSwitchLocalePath()

const languages = computed(() => locales.value
  .map(one => ({ code: one.code, name: one.name, to: switchLocalePath(one.code) || localePath('/', one.code) }))
  .sort((a, b) => b.code.localeCompare(a.code)))
</script>

<template>
  <div role="group" :aria-label="t('lang.label')" class="inline-flex h-[42px] items-center rounded-full bg-secondary p-1 text-[14.5px] font-semibold">
    <NuxtLink
      v-for="one in languages"
      :key="one.code"
      :to="one.to"
      :lang="one.code"
      :hreflang="one.code"
      :title="one.name"
      :aria-label="one.name"
      :aria-current="one.code === locale ? 'true' : undefined"
      class="grid h-full min-w-10 place-items-center rounded-full px-2.5 no-underline"
      :class="one.code === locale ? 'bg-white text-foreground shadow-xs' : 'text-muted-foreground hover:text-foreground'"
    >{{ one.code.toUpperCase() }}</NuxtLink>
  </div>
</template>
