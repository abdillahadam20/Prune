<script setup lang="ts">
import { AppWindow, ArrowUpRight, HardDrive, Lock, MemoryStick, Power } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openStartupList, type OpenApp } from '../api'
import MemoryChart from '../components/MemoryChart.vue'
import { appMemory, memory, tr } from '../language'
import { isIdle, runOf, state, toggleApp } from '../state'

const isListFailed = ref(false)
const usage = computed(() => state.reading?.usage)
const problems = computed(() => state.reading?.health.problems ?? [])
const title = computed(() => {
  if (problems.value.includes('swap')) return tr('Memory is full and spilling to disk', 'Memori penuh dan meluber ke disk')
  if (problems.value.includes('memory')) return tr('Memory is almost full', 'Memori hampir penuh')
  return usage.value ? tr('Plenty of memory left', 'Memori masih lega') : tr('Optimize', 'Optimalkan')
})
const subtitle = computed(() => problems.value.includes('swap')
  ? tr('When memory runs out, Windows parks part of it on the disk (the page file), and that slows your PC down.', 'Saat memori habis, Windows menitipkan isinya ke disk (page file), dan itu membuat PC lambat.')
  : tr('Closing apps you are not using gives their memory back. Tick the ones to close.', 'Menutup app yang tidak dipakai mengembalikan memorinya. Centang yang mau ditutup.'))
const figures = computed(() => {
  if (!usage.value) return []
  const { memoryUsed, memoryTotal, swapUsed, swapTotal } = usage.value
  const of = tr('of', 'dari')
  return [
    { icon: MemoryStick, name: tr('Memory used', 'Memori terpakai'), value: `${memory(memoryUsed)} ${of} ${memory(memoryTotal, 0)} GB`, isHigh: false },
    { icon: HardDrive, name: tr('Page file on disk', 'Page file di disk'), value: swapUsed ? `${memory(swapUsed)} ${of} ${memory(swapTotal)} GB` : tr('Not used', 'Tidak dipakai'), isHigh: swapUsed > swapTotal * 0.85 },
    { icon: Power, name: tr('To empty it', 'Cara mengosongkannya'), value: tr('Close heavy apps, or restart', 'Tutup app berat, atau restart'), isHigh: false },
  ]
})
const groups = computed(() => {
  const apps = state.apps ?? []
  return [
    {
      title: tr('Open but not in use', 'Terbuka tapi sedang tidak dipakai'), remark: tr('you can open them again any time', 'ditutup, bisa dibuka lagi kapan saja'), apps: apps.filter(isIdle),
      empty: tr('None yet. Apps you have not used for 30 minutes show up here, counted from when Prune was opened.', 'Belum ada. App yang 30 menit tidak kamu pakai akan muncul di sini, dihitung sejak Prune dibuka.'),
    },
    { title: tr('Other open apps', 'App lain yang terbuka'), remark: '', apps: apps.filter((app) => !isIdle(app)), empty: tr('No other apps are open.', 'Tidak ada app lain yang terbuka.') },
  ]
})
const largest = computed(() => Math.max(...(state.apps ?? []).map((app) => app.memory), 1))

function use(app: OpenApp) {
  if (app.program) return tr('running ', 'menjalankan ') + app.program
  if (app.isInFront) return tr('in use now', 'sedang dipakai')
  const minutes = Math.floor(app.idleSeconds / 60)
  const length = minutes >= 60 ? `${Math.floor(minutes / 60)} ${tr('h', 'jam')}` : `${minutes} ${tr('min', 'menit')}`
  if (minutes < 1) return app.wasUsed ? tr('used just now', 'baru saja dipakai') : tr('just started tracking', 'baru mulai dicatat')
  return app.wasUsed ? tr(`not used for ${length}`, `tidak dipakai ${length}`) : tr(`not used for ${length}`, `belum dipakai ${length} ini`)
}

function openList() {
  isListFailed.value = false
  openStartupList().catch(() => { isListFailed.value = true })
}
</script>

<template>
  <header class="mb-8">
    <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ title }}</h1>
    <p class="mt-1.5 text-[15px] text-dim">{{ subtitle }}</p>
  </header>
  <dl class="mb-8 grid grid-cols-3 gap-4">
    <div v-for="figure in figures" :key="figure.name" class="min-w-0">
      <dt class="flex items-center gap-2 text-[13px] text-dim"><component :is="figure.icon" :size="14" class="shrink-0" /><span class="truncate">{{ figure.name }}</span></dt>
      <dd class="mt-2 text-[15px] font-semibold min-[1320px]:text-[17px]" :class="{ 'text-red': figure.isHigh }">{{ figure.value }}</dd>
    </div>
  </dl>
  <MemoryChart v-if="usage" class="mb-9" />
  <p v-if="state.appsFailed" class="mb-8 text-amber">{{ tr('Windows did not tell which apps are open. Prune tries again by itself.', 'Windows tidak memberi tahu app apa saja yang terbuka. Prune akan mencoba lagi sendiri.') }}</p>
  <fieldset v-if="state.apps" :disabled="state.isRunningPlan">
    <section v-for="group in groups" :key="group.title" class="mb-8">
      <h2 class="flex justify-between gap-4 border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">{{ group.title }}<span class="text-[13px] font-normal text-dim">{{ group.remark }}</span></h2>
      <p v-if="!group.apps.length" class="border-b border-line py-4 text-sm text-dim">{{ group.empty }}</p>
      <label v-for="app in group.apps" :key="runOf(app)" class="flex h-[47px] items-center gap-3.5 border-b border-line" :class="app.program ? 'cursor-default' : 'cursor-pointer'">
        <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="app.program !== null" :checked="!app.program && state.ticked.has(runOf(app))" @change="toggleApp(app)" />
        <AppWindow :size="20" :stroke-width="1.5" class="shrink-0 text-dim" />
        <span class="min-w-0 flex-1 truncate text-[15px] font-medium">{{ app.name }}</span>
        <span class="w-[176px] shrink-0 truncate text-[13px] text-dim">{{ use(app) }}</span>
        <span class="hidden h-1.5 w-[110px] shrink-0 overflow-hidden rounded-full bg-track min-[1320px]:block"><i class="block h-full min-w-0.5 rounded-full bg-ink" :style="{ width: `${app.memory / largest * 100}%` }" /></span>
        <span class="w-[66px] shrink-0 text-right text-[15px] font-medium tabular-nums">{{ appMemory(app.memory) }}</span>
      </label>
    </section>
  </fieldset>
  <section class="mb-8">
    <h2 class="border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">{{ tr('Opens when your PC starts', 'Ikut menyala saat PC dinyalakan') }}</h2>
    <div class="flex items-center gap-5 border-b border-line py-3.5 text-sm">
      <p class="flex-1 text-dim">{{ isListFailed ? tr('The page did not open. You find it in Settings, under Apps, Startup.', 'Halamannya tidak terbuka. Kamu bisa menemukannya di Pengaturan, Aplikasi, Startup.') : tr('Windows keeps this list. You can see it and turn apps off in Settings.', 'Daftar ini disimpan Windows. Kamu bisa melihat dan mematikannya di Pengaturan.') }}</p>
      <button type="button" class="flex shrink-0 items-center gap-1.5 text-[13px] font-semibold text-brand" @click="openList">{{ tr('Open the list', 'Buka daftarnya') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
    </div>
  </section>
  <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
    <Lock :size="14" class="mt-0.5 shrink-0" />
    <div class="space-y-1.5">
      <p>{{ tr('Apps are closed normally, the same as the X in their corner. Most apps ask first when something is not saved.', 'App ditutup secara normal, sama seperti tombol X di pojoknya. Kalau ada file belum disimpan, app-nya biasanya bertanya dulu.') }}</p>
      <p>{{ tr('Servers and databases that an app runs stop with it. A terminal that is running a program cannot be ticked.', 'Server atau database yang dijalankan sebuah app ikut berhenti. Terminal yang sedang menjalankan program tidak bisa dicentang.') }}</p>
      <p>{{ tr("App sizes include the part that sits in the page file, so together they can exceed your PC's memory.", 'Ukuran app mencakup bagiannya yang ada di page file, jadi jumlahnya bisa melebihi memori PC kamu.') }}</p>
    </div>
  </div>
</template>
