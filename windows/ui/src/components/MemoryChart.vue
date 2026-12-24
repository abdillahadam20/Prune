<script setup lang="ts">
import { computed } from 'vue'
import { memory, tr } from '../language'
import { HISTORY, state } from '../state'

/** Memory over the last five minutes. The line starts where Prune started watching. */
const total = computed(() => state.reading?.usage.memoryTotal ?? 0)
const points = computed(() => {
  const now = state.memoryHistory.at(-1)?.at ?? 0
  return state.memoryHistory.map(({ at, used }) => ({ x: Math.max(1 - (now - at) / HISTORY, 0) * 100, y: (1 - Math.min(used / (total.value || 1), 1)) * 100 }))
})
const line = computed(() => points.value.map(({ x, y }) => `${x},${y}`).join(' '))
const last = computed(() => points.value.at(-1))
</script>

<template>
  <div role="img" :aria-label="tr('Memory over the last five minutes', 'Grafik memori lima menit terakhir')" class="flex gap-2.5 text-xs text-dim">
    <div class="flex h-[150px] w-5 flex-col justify-between text-right leading-none"><span v-for="share in [1, 0.5, 0]" :key="share" class="-my-1.5">{{ memory(total * share, 0) }}</span></div>
    <div class="min-w-0 flex-1">
      <div class="relative h-[150px]">
        <i v-for="top in [0, 50, 100]" :key="top" class="absolute inset-x-0 h-px bg-line" :style="{ top: `${top}%` }" />
        <svg v-if="last" viewBox="0 0 100 100" preserveAspectRatio="none" class="absolute inset-0 size-full overflow-visible text-ink">
          <polygon :points="`${points[0]!.x},100 ${line} ${last.x},100`" fill="currentColor" fill-opacity="0.07" />
          <polyline :points="line" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" vector-effect="non-scaling-stroke" />
        </svg>
        <i v-if="last" class="absolute size-[9px] -translate-1/2 rounded-full bg-ink" :style="{ left: `${last.x}%`, top: `${last.y}%` }" />
      </div>
      <div class="mt-3 flex justify-between"><span>{{ tr('5 minutes ago', '5 menit lalu') }}</span><span>{{ tr('now, in GB', 'sekarang, dalam GB') }}</span></div>
    </div>
  </div>
</template>
