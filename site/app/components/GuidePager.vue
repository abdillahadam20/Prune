<script setup lang="ts">
type Entry = { path: string, title: string }

const props = defineProps<{ previous?: Entry, next?: Entry }>()
const { t, locale } = useI18n()
const localePath = useLocalePath()

// The word for each side, in the page's language.
const words = computed(() => ({
  previous: locale.value === 'id' ? 'Sebelumnya' : 'Previous',
  next: locale.value === 'id' ? 'Berikutnya' : 'Next',
}))

const link = 'block max-w-[46%] no-underline'
const label = 'block text-[14.5px] text-muted-foreground'
const title = 'block font-semibold text-primary'
</script>

<template>
  <nav class="mt-20 flex flex-wrap justify-between gap-x-6 gap-y-5 border-t border-border pt-8" :aria-label="t('guide.pager')">
    <NuxtLink v-if="previous" :to="localePath(previous.path)" :class="link">
      <span :class="label">{{ words.previous }}</span>
      <span :class="title">{{ previous.title }}</span>
    </NuxtLink>
    <NuxtLink v-if="next" :to="localePath(next.path)" :class="[link, 'ml-auto text-right']">
      <span :class="label">{{ words.next }}</span>
      <span :class="title">{{ next.title }}</span>
    </NuxtLink>
  </nav>
</template>
