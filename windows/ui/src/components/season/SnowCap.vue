<script setup lang="ts">
import { computed, useTemplateRef } from 'vue'
import { useSize } from '../../size'

/** Along the top of the green card. */
const box = useTemplateRef<HTMLElement>('box')
const size = useSize(box)
const bumps = [[46, 11], [62, 17], [38, 9], [74, 14], [52, 20]] as const
const outline = computed(() => {
  const width = size.width - 1
  let path = `M1 15Q1 1 18 1H${width - 18}Q${width} 1 ${width} 15`
  for (let x = width, index = 0; x > 1; index++) {
    const [wide, deep] = bumps[index % bumps.length]!
    // A last sliver would hang down like a tooth.
    const next = x - wide < 30 ? 1 : x - wide
    path += `Q${(x + next) / 2} ${12 + deep} ${next} 12`
    x = next
  }
  return `${path}Z`
})
</script>

<template>
  <span ref="box" aria-hidden="true" class="pointer-events-none absolute inset-x-0 -top-1.5 h-8"><svg v-if="size.width" :width="size.width" height="32"><path :d="outline" fill="#fff" stroke="var(--snow-edge)" /></svg></span>
</template>
