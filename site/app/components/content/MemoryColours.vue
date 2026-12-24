<script setup lang="ts">
/** The three colours of the Memory Pressure graph, green first. */
defineProps<{ colours: { name: string, text: string }[] }>()
const graphs = [
  { fill: 'fill-mac-green', path: 'M0 62c30-6 46 4 78-2s52-8 82-2 40-4 60-2v44H0z' },
  { fill: 'fill-mac-yellow', path: 'M0 60c28-4 40-22 72-20s50 12 80 0 46-10 68-8v68H0z' },
  { fill: 'fill-mac-red', path: 'M0 56c22-6 34-34 62-36s40 10 66-4 60-8 92-10v94H0z' },
]
</script>

<template>
  <div class="mt-7 grid gap-3 sm:grid-cols-3">
    <div v-for="(colour, at) in colours" :key="colour.name" class="overflow-hidden rounded-[20px] bg-muted">
      <svg viewBox="0 0 220 100" preserveAspectRatio="none" class="block h-24 w-full bg-white" aria-hidden="true"><path :d="graphs[at]?.path" :class="graphs[at]?.fill" /></svg>
      <div class="px-5 pt-4 pb-5">
        <b class="block text-[19px]">{{ colour.name }}</b>
        <span class="block text-[15.5px] text-muted-foreground">{{ colour.text }}</span>
      </div>
    </div>
  </div>
</template>
