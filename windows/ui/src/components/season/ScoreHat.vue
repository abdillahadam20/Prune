<script setup lang="ts">
import type { Season } from '../../season'

/** On the first digit of the score, a little askew. */
defineProps<{ season: Season }>()
const rays = Array.from({ length: 8 }, (_, index) => { const angle = index * Math.PI / 4; return `M50 11L${50 + Math.cos(angle) * 11} ${11 + Math.sin(angle) * 11}` }).join('')
</script>

<template>
  <svg viewBox="0 0 100 84" aria-hidden="true" class="pointer-events-none absolute -rotate-[16deg] overflow-visible">
    <template v-if="season === 'christmas'">
      <path d="M82 66C78 40 68 12 48 8C26 4 10 20 8 40C14 38 22 32 28 34C22 42 18 54 18 66Z" fill="#d93a3f" />
      <path d="M28 34C34 28 40 25 48 25" fill="none" stroke="#a3262c" stroke-width="3" stroke-linecap="round" />
      <g fill="#fff" stroke="var(--snow-edge)" stroke-width="1.6"><rect x="8" y="58" width="84" height="21" rx="10.5" /><circle cx="10" cy="45" r="9" /></g>
    </template>
    <template v-else>
      <clipPath id="party"><path d="M50 10L80 72Q50 84 20 72Z" /></clipPath>
      <g clip-path="url(#party)"><path d="M0 0H100V84H0Z" fill="#f2b63c" /><path d="M10 38L90 14M10 58L90 34M10 78L90 54" stroke="#c4432b" stroke-width="6" /></g>
      <path :d="rays" stroke="#c4432b" stroke-width="3.5" stroke-linecap="round" />
    </template>
  </svg>
</template>
