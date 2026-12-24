<script setup lang="ts">
/** The end of a post: what Prune does about it, and where to get it. */
defineProps<{ title: string }>()
const { t } = useI18n()
const localePath = useLocalePath()
</script>

<template>
  <aside class="mt-20 rounded-[28px] bg-deep bg-dots-deep px-9 py-9 text-white max-sm:px-6 [&_p]:text-deep-dim [&_p_a]:text-white [&_code]:bg-deep-quiet! [&_code]:text-white! [&_code]:whitespace-nowrap">
    <p class="mt-0! text-[clamp(26px,3vw,34px)] leading-tight font-bold tracking-[-.03em] text-white!">{{ title }}</p>
    <slot />
    <NuxtLink class="mt-7 inline-flex h-12 items-center rounded-full bg-white px-6 font-semibold text-deep no-underline hover:bg-deep-dim" :to="`${localePath('/')}#download`">{{ t('blog.get') }}</NuxtLink>
  </aside>
</template>
