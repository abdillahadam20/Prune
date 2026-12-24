<script setup lang="ts">
import { computed } from 'vue'
import type { GraphRow } from '../../api'
import { color, type Tint } from '../../colors'
import { laneTint, STEP } from '../../history'

/** The part of the branch lines that belongs to one row. Rows touch, so the lines join up. */
const props = defineProps<{ graph: GraphRow; lanes: number; height: number; /** The first lane's colour, when one branch is shown. */ tint?: Tint; isHollow?: boolean; isSmall?: boolean }>()

const paint = (lane: number) => color(lane === 0 && props.tint ? props.tint : laneTint(lane))
const x = (lane: number) => (lane + 0.5) * STEP
const middle = computed(() => props.height / 2)
const line = (from: [number, number], to: [number, number]) =>
  `M ${from[0]} ${from[1]} C ${from[0]} ${(from[1] + to[1]) / 2} ${to[0]} ${(from[1] + to[1]) / 2} ${to[0]} ${to[1]}`

const lines = computed(() => [
  ...props.graph.passing.map((lane) => ({ id: `passing-${lane}`, d: line([x(lane), 0], [x(lane), props.height]), stroke: paint(lane) })),
  ...props.graph.incoming.map((lane) => ({ id: `incoming-${lane}`, d: line([x(lane), 0], [x(props.graph.lane), middle.value]), stroke: paint(lane) })),
  ...props.graph.outgoing.map((lane) => ({ id: `outgoing-${lane}`, d: line([x(props.graph.lane), middle.value], [x(lane), props.height]), stroke: paint(lane) })),
])
</script>

<template>
  <svg :width="lanes * STEP" :height="height" class="shrink-0 overflow-hidden" aria-hidden="true">
    <path v-for="drawn in lines" :key="drawn.id" :d="drawn.d" :stroke="drawn.stroke" stroke-width="2" fill="none" />
    <circle :cx="x(graph.lane)" :cy="middle" :r="isSmall ? 3.5 : 5" :fill="isHollow ? 'var(--color-surface)' : paint(graph.lane)" :stroke="isHollow ? paint(graph.lane) : 'none'" stroke-width="2" />
  </svg>
</template>
