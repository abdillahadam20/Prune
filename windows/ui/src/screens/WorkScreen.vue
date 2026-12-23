<script setup lang="ts">
import { LoaderCircle, RotateCw } from 'lucide-vue-next'
import { computed } from 'vue'
import type { Category, WorkItem } from '../api'
import { counted, gigabytes, tr } from '../language'
import { cleanItems, isPlanned, openTaskItems, openWork, rescan, state, toggle } from '../state'
import { displayName, groups, reason, removalBlocker, subtitle } from '../wording'

const title = computed(() => {
  if (!state.work) return tr('Work', 'Pekerjaan')
  if (!openWork.value.length) return tr('No open work', 'Tidak ada pekerjaan terbuka')
  const projects = new Set(openWork.value.map((item) => item.repo)).size
  return counted(openWork.value.length, 'open task', 'pekerjaan terbuka') + tr(' in ', ' di ') + counted(projects, 'project', 'proyek')
})
const lists = computed(() => (['active', 'done', 'needsCheck'] as Category[])
  .map((category) => ({ category, ...groups[category], items: openWork.value.filter((item) => item.category === category) }))
  .filter((list) => list.items.length))

/** The plan on the right removes what is ticked, after asking. */
const planned = (item: WorkItem) => [...cleanItems.value, ...openTaskItems.value].find((row) => row.path === item.worktree.path && row.work)
const blocker = (item: WorkItem) => item.category === 'done' ? null : removalBlocker(item)
</script>

<template>
  <header class="mb-8">
    <div class="flex items-center justify-between gap-4">
      <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ title }}</h1>
      <button :disabled="state.isScanning" class="flex h-8 shrink-0 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="rescan">
        <component :is="state.isScanning ? LoaderCircle : RotateCw" :size="14" :class="{ 'animate-spin': state.isScanning }" />{{ tr('Scan again', 'Pindai ulang') }}
      </button>
    </div>
    <p class="mt-1.5 text-[15px] text-dim">{{ tr('Each task is a copy of a project (a git worktree) opened for one job.', 'Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.') }}</p>
  </header>
  <p v-if="state.scanFailed" class="text-amber">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</p>
  <p v-else-if="!state.work" class="text-dim">{{ tr('Looking for your projects…', 'Mencari pekerjaan kamu…') }}</p>
  <section v-for="list in lists" :key="list.category" class="mb-8">
    <h2 class="flex justify-between border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">{{ list.title() }}<span class="text-[13px] font-normal text-dim">{{ list.category === 'done' ? tr('ticked ones are in the plan', 'yang dicentang masuk rencana') : counted(list.items.length, 'task', 'pekerjaan') }}</span></h2>
    <component :is="planned(item) ? 'label' : 'div'" v-for="item in list.items" :key="item.worktree.path" :title="item.worktree.path" class="flex items-center gap-3.5 border-b border-line py-3">
      <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="!planned(item) || state.isRunningPlan" :title="blocker(item) ?? undefined" :aria-label="displayName(item)" :checked="!!planned(item) && isPlanned(planned(item)!)" @change="toggle(planned(item)!)" />
      <span class="grid size-8 shrink-0 place-items-center rounded-lg" :class="list.tint"><component :is="list.icon" :size="15" :stroke-width="2.25" /></span>
      <div class="min-w-0 flex-1"><p class="truncate text-[15px] font-medium">{{ displayName(item) }}</p><p class="truncate text-[12.5px] text-dim">{{ subtitle(item) }}</p></div>
      <p class="w-[200px] shrink-0 text-[13px] text-dim">{{ reason(item) }}</p>
      <p class="w-16 shrink-0 text-right text-[15px] font-medium">{{ planned(item) ? gigabytes(planned(item)!.bytes) : '' }}</p>
    </component>
  </section>
</template>
