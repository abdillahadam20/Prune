<script setup lang="ts">
type Entry = { path: string, title: string, section: string }

const props = defineProps<{ pages: Entry[], current: string }>()
const { t } = useI18n()
const localePath = useLocalePath()

// Grouped by the section in the front matter, in the order the pages arrive.
const sections = computed(() => {
  const names = [...new Set(props.pages.map(page => page.section))]
  return names.map(name => ({ name, pages: props.pages.filter(page => page.section === name) }))
})

const link = 'block rounded-[7px] px-3 py-1.5 -ml-3 text-muted-foreground no-underline hover:bg-muted hover:text-foreground'
</script>

<template>
  <nav class="columns-2 text-[15.5px] md:sticky md:top-[104px] md:columns-1 md:self-start" :aria-label="t('guide.contents')">
    <template v-for="section in sections" :key="section.name">
      <strong class="mt-[22px] mb-1.5 block font-[650] first:mt-0">{{ t(`guide.sections.${section.name}`) }}</strong>
      <NuxtLink
        v-for="page in section.pages"
        :key="page.path"
        :to="localePath(page.path)"
        :class="[link, page.path === current ? 'bg-accent font-semibold text-accent-foreground hover:bg-accent hover:text-accent-foreground' : '']"
        :aria-current="page.path === current ? 'page' : undefined"
      >{{ page.title }}</NuxtLink>
    </template>
  </nav>
</template>
