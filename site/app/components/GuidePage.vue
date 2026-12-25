<script setup lang="ts">
const props = defineProps<{ title: string, path: string }>()
const { locale } = useI18n()

const { data } = await useAsyncData(`guide-list-${locale.value}`, () => guideList(locale.value))

const entries = computed(() => data.value ?? [])
const topics = computed(() => entries.value.filter(entry => entry.path !== '/guide'))
const here = computed(() => entries.value.findIndex(entry => entry.path === props.path))
const previous = computed(() => (here.value > 0 ? entries.value[here.value - 1] : undefined))
const next = computed(() => (here.value >= 0 ? entries.value[here.value + 1] : undefined))
</script>

<template>
  <!-- minmax(0, 1fr) on phones too: a long command scrolls in its own box and does not widen the page. -->
  <div class="wrap grid grid-cols-[minmax(0,1fr)] gap-10 pt-[72px] pb-[110px] md:grid-cols-[220px_minmax(0,1fr)] md:gap-[72px]">
    <GuideContents :pages="topics" :current="path" />
    <article class="max-w-[780px]">
      <h1 class="text-[clamp(38px,5vw,62px)]">{{ title }}</h1>
      <div class="doc"><slot /></div>
      <GuidePager :previous="previous" :next="next" />
    </article>
  </div>
</template>
