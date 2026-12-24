<script setup lang="ts">
import { Activity, AppWindow, ArrowUpRight, HardDrive, Lock, MemoryStick, Moon, Power } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openStartupList, type OpenApp } from '../api'
import { color } from '../colors'
import AppBadge from '../components/AppBadge.vue'
import GroupHeader from '../components/GroupHeader.vue'
import MemoryChart from '../components/MemoryChart.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { appMemory, memory, tr } from '../language'
import { appItems, isIdle, runOf, state, toggleApp, total } from '../state'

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
type Card = 'idle' | 'open' | 'memory' | 'startup'
const idle = computed(() => (state.apps ?? []).filter(isIdle))
/** Nothing counts as unused in the first half hour, and an empty list is a poor start. */
const card = ref<Card>(idle.value.length ? 'idle' : 'open')
const cards = computed(() => [
  { id: 'idle' as Card, icon: Moon, title: tr('Not in use', 'Lama diam'), note: tr('for 30 minutes or more', '30 menit atau lebih'), value: state.apps ? String(idle.value.length) : undefined },
  { id: 'open' as Card, icon: AppWindow, title: tr('Open apps', 'App terbuka'), note: tr('everything that runs', 'semua yang jalan'), value: state.apps ? String(state.apps.length) : undefined },
  { id: 'memory' as Card, icon: Activity, title: tr('Memory graph', 'Grafik memori'), note: tr('last 5 minutes', '5 menit terakhir'), value: usage.value ? `${Math.round(usage.value.memoryUsed / usage.value.memoryTotal * 100)}%` : undefined },
  { id: 'startup' as Card, icon: Power, title: tr('At startup', 'Saat dinyalakan'), note: tr('opens with your PC', 'ikut menyala') },
])
const list = computed(() => card.value === 'idle'
  ? { title: tr('Open but not in use', 'Terbuka tapi sedang tidak dipakai'), apps: idle.value, empty: tr('None yet. Apps you have not used for 30 minutes show up here, counted from when Prune was opened.', 'Belum ada. App yang 30 menit tidak kamu pakai akan muncul di sini, dihitung sejak Prune dibuka.') }
  : { title: tr('Open apps', 'App terbuka'), apps: state.apps ?? [], empty: tr('No apps are open.', 'Tidak ada app yang terbuka.') })

/** What memory use looks like once the ticked apps are closed. */
const panel = computed(() => {
  if (!usage.value) return null
  const { memoryUsed, memoryTotal } = usage.value
  const closing = Math.min(total(appItems.value), memoryUsed)
  const now = tr(`now ${memory(memoryUsed)} of ${memory(memoryTotal, 0)} GB`, `sekarang ${memory(memoryUsed)} dari ${memory(memoryTotal, 0)} GB`)
  const biggest = [...appItems.value].sort((a, b) => b.bytes - a.bytes)
  const rest = total(biggest.slice(5))
  return {
    headline: `${closing ? '± ' : ''}${memory(memoryUsed - closing)} GB ${tr('used', 'terpakai')}`,
    caption: closing ? now + tr('. Windows may fill the free part again with what it had parked in the page file.', '. Windows bisa mengisi lagi bagian yang kosong dengan isi page file.') : now,
    bar: [{ share: memoryUsed - closing, color: color('ink') }, { share: closing, color: color('amber') }, { share: memoryTotal - memoryUsed, color: color('track') }],
    lines: [...biggest.slice(0, 5).map((item) => ({ name: item.name, color: color('amber'), value: appMemory(item.bytes) })), ...(rest ? [{ name: tr('Others', 'Lainnya'), color: color('amber'), value: appMemory(rest) }] : [])],
  }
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
  <ScreenHeader :title="title" :subtitle="subtitle" />
  <ToolCards v-model="card" :cards="cards" class="mb-6" />
  <template v-if="card === 'memory'">
    <dl class="mb-8 grid grid-cols-3 gap-4">
      <div v-for="figure in figures" :key="figure.name" class="min-w-0">
        <dt class="flex items-center gap-2 text-[13px] text-dim"><component :is="figure.icon" :size="14" class="shrink-0" /><span class="truncate">{{ figure.name }}</span></dt>
        <dd class="mt-2 text-[15px] font-semibold wide:text-[17px]" :class="{ 'text-red': figure.isHigh }">{{ figure.value }}</dd>
      </div>
    </dl>
    <MemoryChart v-if="usage" />
  </template>
  <section v-else-if="card === 'startup'">
    <GroupHeader :title="tr('Opens when your PC starts', 'Ikut menyala saat PC dinyalakan')" />
    <div class="flex items-center gap-5 border-b border-line py-3.5 text-sm">
      <p class="flex-1 text-dim">{{ isListFailed ? tr('The page did not open. You find it in Settings, under Apps, Startup.', 'Halamannya tidak terbuka. Kamu bisa menemukannya di Pengaturan, Aplikasi, Startup.') : tr('Windows keeps this list. You can see it and turn apps off in Settings.', 'Daftar ini disimpan Windows. Kamu bisa melihat dan mematikannya di Pengaturan.') }}</p>
      <button type="button" class="flex shrink-0 items-center gap-1.5 text-[13px] font-semibold text-brand" @click="openList">{{ tr('Open the list', 'Buka daftarnya') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
    </div>
  </section>
  <SplitView v-else>
    <p v-if="state.appsFailed" class="mb-6 text-amber">{{ tr('Windows did not tell which apps are open. Prune tries again by itself.', 'Windows tidak memberi tahu app apa saja yang terbuka. Prune akan mencoba lagi sendiri.') }}</p>
    <fieldset v-if="state.apps" :disabled="state.isRunningPlan" class="mb-8">
      <GroupHeader :title="list.title" :remark="tr('you can open them again any time', 'ditutup, bisa dibuka lagi kapan saja')" />
      <p v-if="!list.apps.length" class="border-b border-line py-4 text-sm text-dim">{{ list.empty }}</p>
      <label v-for="app in list.apps" :key="runOf(app)" class="flex h-[47px] items-center gap-3.5 border-b border-line" :class="app.program ? 'cursor-default' : 'cursor-pointer'">
        <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="app.program !== null" :checked="!app.program && state.ticked.has(runOf(app))" @change="toggleApp(app)" />
        <AppBadge :app="app" :size="30" />
        <span class="min-w-0 flex-1 truncate text-[15px] font-medium">{{ app.name }}</span>
        <span class="w-[176px] shrink-0 truncate text-[13px] text-dim">{{ use(app) }}</span>
        <span class="hidden h-1.5 w-[110px] shrink-0 overflow-hidden rounded-full bg-track wide:block"><i class="block h-full min-w-0.5 rounded-full bg-ink" :style="{ width: `${app.memory / largest * 100}%` }" /></span>
        <span class="w-[66px] shrink-0 text-right text-[15px] font-medium tabular-nums">{{ appMemory(app.memory) }}</span>
      </label>
    </fieldset>
    <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
      <Lock :size="14" class="mt-0.5 shrink-0" />
      <div class="space-y-1.5">
        <p>{{ tr('Apps are closed normally, the same as the X in their corner. Most apps ask first when something is not saved.', 'App ditutup secara normal, sama seperti tombol X di pojoknya. Kalau ada file belum disimpan, app-nya biasanya bertanya dulu.') }}</p>
        <p>{{ tr('Servers and databases that an app runs stop with it. A terminal that is running a program cannot be ticked.', 'Server atau database yang dijalankan sebuah app ikut berhenti. Terminal yang sedang menjalankan program tidak bisa dicentang.') }}</p>
        <p>{{ tr('App sizes count only what sits in memory now. What Windows parked in the page file is not in them.', 'Ukuran app hanya menghitung yang ada di memori sekarang. Yang dititipkan Windows ke page file tidak termasuk.') }}</p>
      </div>
    </div>
    <template #panel>
      <SidePanel v-if="panel" :title="tr('Memory after closing', 'Memori setelah ditutup')" v-bind="panel" :note="tr('Apps are closed normally, so they can ask you to save first.', 'Ditutup dengan cara biasa, jadi app bisa meminta kamu menyimpan dulu.')" />
    </template>
  </SplitView>
</template>
