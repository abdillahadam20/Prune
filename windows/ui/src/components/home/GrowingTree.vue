<script setup lang="ts">
import { onBeforeUnmount, onMounted, ref } from 'vue'

/** The logo growing: trunk, one branch, the other branch, then the buds. A part turns solid when its step is done. */
const props = defineProps<{ grown: number }>()

/** Each runs the way it grows. */
const limbs = ['M965 1545V495', 'M965 1165C965 1090 1000 1027 1050 977L1268 760', 'M965 1400C965 1320 925 1255 880 1207L745 1072C700 1022 665 960 665 885']
const buds = [{ x: 1268, y: 760, color: 'var(--color-logo)' }, { x: 965, y: 495, color: 'var(--color-green)' }]
const isStill = matchMedia('(prefers-reduced-motion: reduce)').matches
/** One run of sap along the growing part takes 1.4 seconds. */
const phase = ref(0.7)
let frame = 0
function draw() {
  if (props.grown <= limbs.length) phase.value = performance.now() % 1400 / 1400
  frame = requestAnimationFrame(draw)
}
onMounted(() => { if (!isStill) draw() })
onBeforeUnmount(() => cancelAnimationFrame(frame))
</script>

<template>
  <svg viewBox="605 367 791 1198" aria-hidden="true" fill="none" stroke-width="80" stroke-linejoin="round">
    <!-- Solid parts go on top, so a branch comes out from behind the trunk. -->
    <path v-for="limb in limbs.slice(grown)" :key="limb" :d="limb" stroke="var(--color-selected)" />
    <path v-if="limbs[grown]" :d="limbs[grown]" stroke="var(--color-green)" pathLength="1" :stroke-dasharray="`${1 - (1 - Math.min(phase / 0.75, 1)) ** 2} 2`" :stroke-opacity="1 - Math.max(phase - 0.75, 0) / 0.25" />
    <path v-for="limb in limbs.slice(0, grown)" :key="`solid ${limb}`" :d="limb" stroke="var(--color-logo)" />
    <circle v-for="bud in buds" :key="bud.x" :cx="bud.x" :cy="bud.y" :r="108 * (grown === limbs.length ? 0.75 + 0.25 * Math.sin(phase * 2 * Math.PI) : 1)" :fill="grown > limbs.length ? bud.color : grown === limbs.length ? 'var(--color-green)' : 'var(--color-selected)'" />
  </svg>
</template>
