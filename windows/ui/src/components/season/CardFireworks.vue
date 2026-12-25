<script setup lang="ts">
/** On the green card, in the room its words leave free. */
function burst(radius: number) {
  const at = (distance: number, index: number) => `${(Math.cos(index * Math.PI / 9) * distance).toFixed(1)} ${(Math.sin(index * Math.PI / 9) * distance).toFixed(1)}`
  return Array.from({ length: 18 }, (_, index) => { const reach = radius * (index % 2 ? 0.7 : 1); return `M${at(radius * 0.4, index)}L${at(reach, index)}M${at(reach + 6, index)}h.1` }).join('')
}
const bursts = [
  { radius: 20, color: '#fff', place: 'top-[38px] left-1/2' },
  { radius: 32, color: '#ffd36b', place: 'top-[76px] right-[216px] hidden wide:block' },
  { radius: 20, color: '#ff9c7a', place: 'top-[92px] right-[90px] hidden wide:block' },
]
</script>

<template>
  <span aria-hidden="true" class="pointer-events-none absolute inset-0">
    <svg v-for="item in bursts" :key="item.color" width="1" height="1" class="absolute overflow-visible" :class="item.place"><path :d="burst(item.radius)" :stroke="item.color" stroke-width="2" stroke-linecap="round" /></svg>
  </span>
</template>
