<script setup lang="ts">
// A firework whose rays fork like Prune's twig. It opens, hangs for a moment, burns out and opens again.
// --at says when it first opens, --every how long one round takes.
const props = withDefaults(defineProps<{ color: string, tip: string, rays?: number }>(), { rays: 12 })

const at = (angle: number, distance: number) => [(Math.cos(angle) * distance).toFixed(1), (Math.sin(angle) * distance).toFixed(1)] as const
const lines: { d: string, isFork: boolean }[] = [], dots: { x: string, y: string, r: number, fill: string }[] = []
for (let i = 0; i < props.rays; i++) {
  const angle = 2 * Math.PI * i / props.rays - Math.PI / 2, isLong = i % 2 === 0
  const [x, y] = at(angle, isLong ? 100 : 72)
  lines.push({ d: `M${at(angle, 20).join(' ')}L${x} ${y}`, isFork: false })
  dots.push({ x, y, r: 5, fill: isLong ? props.color : props.tip })
  if (!isLong) continue
  const [forkX, forkY] = at(angle + 0.2, 86)
  lines.push({ d: `M${at(angle, 55).join(' ')}L${forkX} ${forkY}`, isFork: true })
  dots.push({ x: forkX, y: forkY, r: 3.8, fill: props.tip })
}
</script>

<template>
  <svg viewBox="-108 -108 216 216" fill="none" stroke-width="3.4" stroke-linecap="round" class="overflow-visible" aria-hidden="true">
    <path v-for="line in lines" :key="line.d" class="ray" :class="{ fork: line.isFork }" :d="line.d" :stroke="color" pathLength="1" />
    <circle v-for="dot in dots" :key="`${dot.x} ${dot.y}`" class="spark" :cx="dot.x" :cy="dot.y" :r="dot.r" :fill="dot.fill" :style="{ '--x': `${-dot.x}px`, '--y': `${-dot.y}px` }" />
  </svg>
</template>

<style scoped>
.ray, .spark { animation: var(--every, 6s) var(--at, 0s) infinite both; }
.ray { stroke-dasharray: 1 2; animation-name: ray; }
.fork { animation-name: fork; }
.spark { animation-name: spark; }
/* The line grows outwards, and burns away from the middle. */
@keyframes ray {
  0% { stroke-dashoffset: 1; opacity: 0; animation-timing-function: cubic-bezier(.1, .7, .3, 1); }
  2% { opacity: 1; }
  18% { stroke-dashoffset: 0; }
  58% { stroke-dashoffset: 0; opacity: 1; animation-timing-function: ease-in; }
  76%, 100% { stroke-dashoffset: -1; opacity: 0; }
}
@keyframes fork {
  0%, 9% { stroke-dashoffset: 1; opacity: 0; animation-timing-function: ease-out; }
  10% { opacity: 1; }
  20% { stroke-dashoffset: 0; }
  58% { stroke-dashoffset: 0; opacity: 1; animation-timing-function: ease-in; }
  76%, 100% { stroke-dashoffset: -1; opacity: 0; }
}
/* The sparks fly out with the lines, then sink and go out. */
@keyframes spark {
  0% { transform: translate(var(--x), var(--y)); opacity: 0; animation-timing-function: cubic-bezier(.1, .7, .3, 1); }
  4% { opacity: 1; }
  18% { transform: none; }
  62% { transform: none; opacity: 1; animation-timing-function: ease-in; }
  84%, 100% { transform: translateY(16px); opacity: 0; }
}
@media (prefers-reduced-motion: reduce) {
  .ray, .spark { animation: none; }
}
</style>
