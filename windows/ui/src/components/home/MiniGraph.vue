<script setup lang="ts">
import { computed } from 'vue'
import { tr } from '../../language'
import { HISTORY } from '../../state'

/** The last five minutes in a small line. The right edge is now. */
const props = defineProps<{ label: string; value: string; points: { at: number; share: number }[] }>()

const line = computed(() => {
  const now = props.points.at(-1)?.at ?? 0
  return props.points.map(({ at, share }) => ({ x: Math.max(1 - (now - at) / HISTORY, 0) * 160, y: 2 + 37 * (1 - Math.min(Math.max(share, 0), 1)) }))
})
const drawn = computed(() => line.value.map(({ x, y }) => `${x},${y}`).join(' '))
</script>

<template>
  <div class="w-40" :title="tr('The last 5 minutes', '5 menit terakhir')">
    <p class="mb-1.5 flex items-baseline justify-between gap-1 text-[12.5px] text-dim">{{ label }}<strong class="truncate text-sm font-semibold text-ink tabular-nums">{{ value }}</strong></p>
    <svg width="160" height="40" class="rounded-[7px] bg-rail" aria-hidden="true">
      <template v-if="line.length"><polygon :points="`${line[0]!.x},40 ${drawn} 160,40`" fill="currentColor" fill-opacity="0.18" /><polyline :points="drawn" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round" /></template>
    </svg>
  </div>
</template>
