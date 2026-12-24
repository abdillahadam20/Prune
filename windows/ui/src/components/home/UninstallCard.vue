<script setup lang="ts">
import { computed } from 'vue'
import { counted, gigabytes, tr } from '../../language'
import { state } from '../../state'
import AppBadge from '../AppBadge.vue'
import HomeCard from './HomeCard.vue'

const size = (app: { appBytes: number; leftoverBytes: number }) => app.appBytes + app.leftoverBytes
const rare = computed(() => (state.installed ?? []).filter((app) => app.isRare))
/** Rarely used ones first. Without any, the biggest apps are still worth a look. */
const shown = computed(() => [...rare.value.length ? rare.value : state.installed ?? []].sort((a, b) => size(b) - size(a)).slice(0, 5))
const summary = computed(() => {
  if (!state.installed) return state.installedFailed ? tr('The list of apps could not be read.', 'Daftar app tidak bisa dibaca.') : tr('Checking apps…', 'Memeriksa app…')
  if (!rare.value.length) return counted(state.installed.length, 'app', 'app') + tr(' installed, these are the biggest', ' terpasang, ini yang paling besar')
  return `${counted(rare.value.length, 'rarely used app', 'app jarang dipakai')}, ${gigabytes(rare.value.reduce((sum, app) => sum + size(app), 0))}`
})
</script>

<template>
  <HomeCard section="uninstall" icon-class="text-violet" class="bg-violet/12">
    <span class="mt-1 truncate text-[13px] text-dim">{{ summary }}</span>
    <span class="flex min-h-0 flex-1 items-center gap-2">
      <span v-for="app in shown" :key="app.id" class="flex min-w-0 flex-1 flex-col items-center">
        <AppBadge :name="app.name" :size="48" />
        <span class="mt-1.5 max-w-full truncate text-[12.5px] font-medium">{{ app.name }}</span>
        <span class="text-xs text-dim">{{ size(app) ? gigabytes(size(app)) : '?' }}</span>
      </span>
    </span>
  </HomeCard>
</template>
