<script setup lang="ts">
import { ChevronRight, LoaderCircle, RotateCw } from 'lucide-vue-next'
import { computed } from 'vue'
import type { Level } from '../api'
import { gigabytes, tr, today } from '../language'
import { openWork, rescan, state } from '../state'
import { displayName, folderName, groups } from '../wording'

const bands = computed(() => [
  { level: 'troubled' as Level, name: tr('In trouble', 'Bermasalah'), width: 50, tint: 'bg-red' },
  { level: 'untidy' as Level, name: tr('Needs tidying', 'Perlu dirapikan'), width: 30, tint: 'bg-amber' },
  { level: 'healthy' as Level, name: tr('Healthy', 'Sehat'), width: 20, tint: 'bg-green' },
])

const headline = computed(() => ({
  healthy: tr('Your PC is healthy', 'PC kamu sehat'),
  untidy: tr('Your PC needs tidying', 'PC kamu perlu dirapikan'),
  troubled: tr('Your PC is running out of room', 'PC kamu kehabisan ruang'),
})[state.reading!.health.level])

const explanation = computed(() => {
  const { usage, health } = state.reading!
  const free = gigabytes(usage.diskFree)
  const reasons = health.problems.map((problem) => ({
    disk: tr(`only ${free} of disk is left`, `disk tinggal ${free}`),
    swap: tr('memory is spilling to disk', 'memori sudah meluber ke disk'),
    memory: tr('memory is almost full', 'memori hampir penuh'),
  })[problem])
  if (!reasons.length) return tr('There is plenty of disk space and memory.', 'Ruang disk dan memori masih lega.')
  const text = reasons.length === 1 ? reasons[0]! : reasons.slice(0, -1).join(', ') + tr(' and ', ' dan ') + reasons.at(-1)
  return health.level === 'healthy' ? tr(`Still fine, but ${text}.`, `Masih aman, tapi ${text}.`) : `${text.charAt(0).toUpperCase()}${text.slice(1)}.`
})

const active = computed(() => openWork.value.filter((item) => item.category === 'active').sort((a, b) => (b.lastCommit ?? 0) - (a.lastCommit ?? 0)))
</script>

<template>
  <div class="mb-3 flex h-8 items-center justify-between text-sm text-dim">
    <span>{{ today() }}</span>
    <span v-if="state.isScanning" class="flex items-center gap-2"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Looking for projects…', 'Mencari proyek…') }}</span>
    <button v-else class="flex h-8 items-center gap-1.5 rounded-lg bg-brand/11 px-3 text-[13px] font-medium text-brand hover:bg-brand/18" @click="rescan">
      <RotateCw :size="14" />{{ tr('Scan again', 'Pindai ulang') }}
    </button>
  </div>
  <template v-if="state.reading">
    <div class="flex items-center gap-6 min-[1320px]:gap-11">
      <strong class="text-[96px] leading-none tracking-[-0.03em] tabular-nums min-[1320px]:text-[136px]">{{ state.reading.health.value }}</strong>
      <div><h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ headline }}</h1><p class="mt-2 text-[15px] text-dim">{{ explanation }}</p></div>
    </div>
    <div class="relative mt-7 flex gap-[3px]" aria-hidden="true">
      <div v-for="band in bands" :key="band.level" :style="{ width: `${band.width}%` }" class="text-[12.5px]" :class="band.level === state.reading.health.level ? 'font-semibold' : 'text-dim'">
        <div class="mb-2.5 h-1.5 rounded-full" :class="band.level === state.reading.health.level ? band.tint : 'bg-selected/60'" />{{ band.name }}
      </div>
      <i class="absolute -top-1.5 size-[18px] -translate-x-1/2 rounded-full border-[3px] border-white bg-ink" :style="{ left: `clamp(9px, ${state.reading.health.value}%, calc(100% - 9px))` }" />
    </div>
    <section class="mt-10 border-t border-line pt-8">
      <div class="flex items-center gap-4">
        <h2 class="text-[17px] font-semibold">{{ tr('On your disk', 'Isi disk') }}
          <span class="ml-4 text-[13px] font-normal text-dim">{{ gigabytes(state.reading.usage.diskFree) }} {{ tr('free of', 'kosong dari') }} {{ gigabytes(state.reading.usage.diskTotal) }}</span></h2>
        <button class="ml-auto flex items-center gap-1.5 text-[13px] font-semibold text-brand hover:underline" @click="state.section = 'disk'">
          {{ tr('See what is on it', 'Lihat isinya') }}<ChevronRight :size="13" :stroke-width="2.5" />
        </button>
      </div>
      <div class="mt-4 flex h-[30px] gap-[3px]" aria-hidden="true">
        <div class="rounded bg-faint" :style="{ flex: state.reading.usage.diskTotal - state.reading.usage.diskFree }" /><div class="rounded bg-track" :style="{ flex: state.reading.usage.diskFree }" />
      </div>
      <dl class="mt-4 flex gap-12 text-[13px]">
        <div><dt class="flex items-center gap-2 text-dim"><i class="size-2.5 rounded-sm bg-faint" />{{ tr('Used', 'Terpakai') }}</dt><dd class="mt-1 pl-[18px] text-[15px] font-medium">{{ gigabytes(state.reading.usage.diskTotal - state.reading.usage.diskFree) }}</dd></div>
        <div><dt class="flex items-center gap-2 text-dim"><i class="size-2.5 rounded-sm bg-track" />{{ tr('Free', 'Kosong') }}</dt><dd class="mt-1 pl-[18px] text-[15px] font-medium">{{ gigabytes(state.reading.usage.diskFree) }}</dd></div>
      </dl>
    </section>
  </template>
  <section v-if="active.length" class="mt-8 border-t border-line pt-5">
    <h2 class="mb-4 text-[17px] font-semibold">{{ tr('In progress', 'Sedang dikerjakan') }}</h2>
    <div class="grid grid-cols-3 gap-4">
      <button v-for="item in active.slice(0, 3)" :key="item.worktree.path" class="flex min-w-0 items-center gap-3 text-left" @click="state.section = 'work'">
        <span class="grid size-9 shrink-0 place-items-center rounded-[9px]" :class="groups.active.tint"><component :is="groups.active.icon" :size="16" /></span>
        <span class="min-w-0"><span class="block truncate text-sm font-medium">{{ displayName(item) }}</span><span class="block truncate text-xs text-dim">{{ folderName(item.repo) }}</span></span>
      </button>
    </div>
  </section>
</template>
