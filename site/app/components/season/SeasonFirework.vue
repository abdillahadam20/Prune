<script setup lang="ts">
// A firework whose rays fork like Prune's twig.
const props = withDefaults(defineProps<{ color: string, tip: string, rays?: number }>(), { rays: 12 })

const at = (angle: number, distance: number) => `${(Math.cos(angle) * distance).toFixed(1)} ${(Math.sin(angle) * distance).toFixed(1)}`
const lines = Array.from({ length: props.rays }, (_, i) => {
  const angle = 2 * Math.PI * i / props.rays - Math.PI / 2, isLong = i % 2 === 0, end = isLong ? 100 : 72
  return {
    line: `M${at(angle, 20)}L${at(angle, end)}`,
    fork: isLong ? `M${at(angle, 55)}L${at(angle + 0.2, 86)}` : '',
    dot: at(angle, end).split(' '),
    forkDot: isLong ? at(angle + 0.2, 86).split(' ') : null,
    fill: isLong ? props.color : props.tip,
  }
})
</script>

<template>
  <svg viewBox="-108 -108 216 216" fill="none" stroke-width="3.4" stroke-linecap="round" aria-hidden="true">
    <template v-for="ray in lines" :key="ray.line">
      <path :d="ray.line + ray.fork" :stroke="color" />
      <circle :cx="ray.dot[0]" :cy="ray.dot[1]" r="5" :fill="ray.fill" />
      <circle v-if="ray.forkDot" :cx="ray.forkDot[0]" :cy="ray.forkDot[1]" r="3.8" :fill="tip" />
    </template>
  </svg>
</template>
