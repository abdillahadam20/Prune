<script setup lang="ts">
import { computed } from 'vue'
import { appMemory, counted, memory, tr } from '../../language'
import { isIdle, runOf, state } from '../../state'
import AppBadge from '../AppBadge.vue'
import HomeCard from './HomeCard.vue'

const top = computed(() => [...state.apps ?? []].sort((a, b) => b.memory - a.memory).slice(0, 4))
const summary = computed(() => {
  const idle = (state.apps ?? []).filter(isIdle)
  if (idle.length) return counted(idle.length, 'app', 'app') + tr(' not in use, ', ' tidak dipakai, ') + appMemory(idle.reduce((sum, app) => sum + app.memory, 0)) + tr(' of memory', ' memori')
  const usage = state.reading?.usage
  if (!usage) return tr('Reading memory…', 'Membaca memori…')
  const percent = Math.round(usage.memoryUsed / usage.memoryTotal * 100)
  return tr(`Memory ${percent}% used, `, `Memori terpakai ${percent}%, `) + (usage.swapUsed ? `${tr('page file', 'page file')} ${memory(usage.swapUsed)} GB` : tr('no page file', 'page file tidak dipakai'))
})
</script>

<template>
  <HomeCard section="optimize" icon-class="text-amber" class="bg-amber/12">
    <span class="mt-1 truncate text-[13px] text-dim">{{ summary }}</span>
    <span class="mt-2.5 block space-y-1">
      <span v-for="app in top" :key="runOf(app)" class="flex h-[26px] items-center gap-2.5">
        <AppBadge :app="app" :size="22" />
        <span class="min-w-0 flex-1 truncate text-[13.5px] font-medium">{{ app.name }}</span>
        <span class="h-2 min-w-0 flex-1 overflow-hidden rounded-full bg-amber/20"><i class="block h-full min-w-1.5 rounded-full bg-amber" :style="{ width: `${app.memory / (top[0]?.memory || 1) * 100}%` }" /></span>
        <span class="w-[58px] text-right text-[13px] text-dim tabular-nums">{{ appMemory(app.memory) }}</span>
      </span>
    </span>
  </HomeCard>
</template>
