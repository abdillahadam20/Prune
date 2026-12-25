<script setup lang="ts">
import type { Season } from '../../season'

/** A string of lights along the lower edge of the notch, stretched to its width. */
const props = defineProps<{ season: Season }>()
const colors = props.season === 'christmas' ? ['#e5484d', '#f2b63c', '#3dbb74', '#4c93f0'] : ['#f2b63c', '#ffe3a1']
const bulbs = Array.from({ length: 18 }, (_, index) => {
  const place = [0.2, 0.5, 0.8][index % 3]!
  return { left: (Math.floor(index / 3) + place) / 6 * 100, top: 28 * place * (1 - place), color: colors[index % colors.length]! }
})
</script>

<template>
  <div aria-hidden="true" class="pointer-events-none absolute inset-x-[21px] top-[45px] h-6">
    <svg viewBox="0 0 600 16" preserveAspectRatio="none" class="absolute inset-0 h-4 w-full text-logo opacity-75"><path v-for="loop in 6" :key="loop" :d="`M${(loop - 1) * 100} 0Q${loop * 100 - 50} 14 ${loop * 100} 0`" fill="none" stroke="currentColor" stroke-width="1.2" vector-effect="non-scaling-stroke" /></svg>
    <i v-for="(bulb, index) in bulbs" :key="index" class="absolute h-[9px] w-1.5 -translate-x-1/2 rounded-full border-t-2 border-logo" :style="{ left: `${bulb.left}%`, top: `${bulb.top}px`, backgroundColor: bulb.color, boxShadow: `0 1px 6px 2px ${bulb.color}55` }" />
  </div>
</template>
