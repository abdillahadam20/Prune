<script setup lang="ts">
import { computed } from 'vue'
import type { GraphRow } from '../../api'

/** The lines that join each commit to the next, as the Mac draws them. */
const ROW = 48
const STEP = 14
const MIDDLE = ROW / 2
const COLORS = ['var(--color-green)', 'var(--color-blue)', 'var(--color-violet)', 'var(--color-amber)', 'var(--color-red)']

const props = defineProps<{ graph: GraphRow; lanes: number }>()

const color = (lane: number) => COLORS[lane % COLORS.length]!
const x = (lane: number) => (lane + 0.5) * STEP
const line = (from: [number, number], to: [number, number]) =>
  `M ${from[0]} ${from[1]} C ${from[0]} ${(from[1] + to[1]) / 2} ${to[0]} ${(from[1] + to[1]) / 2} ${to[0]} ${to[1]}`

const lines = computed(() => [
  ...props.graph.passing.map((lane) => ({ id: `passing-${lane}`, d: line([x(lane), 0], [x(lane), ROW]), stroke: color(lane) })),
  ...props.graph.incoming.map((lane) => ({ id: `incoming-${lane}`, d: line([x(lane), 0], [x(props.graph.lane), MIDDLE]), stroke: color(lane) })),
  ...props.graph.outgoing.map((lane) => ({ id: `outgoing-${lane}`, d: line([x(props.graph.lane), MIDDLE], [x(lane), ROW]), stroke: color(lane) })),
])
</script>

<template>
  <svg :width="lanes * STEP" :height="ROW" class="shrink-0 overflow-hidden" aria-hidden="true">
    <path v-for="drawn in lines" :key="drawn.id" :d="drawn.d" :stroke="drawn.stroke" stroke-width="2" fill="none" />
    <circle :cx="x(graph.lane)" :cy="MIDDLE" r="4.5" :fill="color(graph.lane)" />
  </svg>
</template>
