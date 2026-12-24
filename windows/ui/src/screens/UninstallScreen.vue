<script setup lang="ts">
import { ArrowUpRight, ChartNoAxesColumn, Hourglass, LayoutGrid, LoaderCircle, Trash2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openAppSettings, type InstalledApp } from '../api'
import { color } from '../colors'
import AppBadge from '../components/AppBadge.vue'
import GroupHeader from '../components/GroupHeader.vue'
import PlanQuestion from '../components/PlanQuestion.vue'
import ScanButton from '../components/ScanButton.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { ago, counted, gigabytes, tr } from '../language'
import { refreshInstalled, runConfirmed, state, toggleUninstall, total, uninstallItem, uninstallItems, type PlanItem } from '../state'

const isSettingsFailed = ref(false)
const apps = computed(() => state.installed ?? [])
const rare = computed(() => apps.value.filter((app) => app.isRare))
const size = (app: InstalledApp) => app.appBytes + app.leftoverBytes
const largest = computed(() => Math.max(...apps.value.map(size), 1))
const title = computed(() => {
  if (!state.installed) return 'Uninstall'
  if (!rare.value.length) return counted(apps.value.length, 'app', 'app') + tr(' installed', ' terpasang')
  return `${counted(rare.value.length, 'rarely used app', 'app jarang dipakai')}, ${gigabytes(rare.value.reduce((sum, app) => sum + size(app), 0))}`
})
type Part = 'rare' | 'all' | 'largest'
const chosen = ref<Part>('rare')
/** Without rarely used apps their card is off, so all of them show. */
const part = computed<Part>({ get: () => chosen.value === 'rare' && !rare.value.length ? 'all' : chosen.value, set: (value) => { chosen.value = value } })
const bySize = computed(() => [...apps.value].sort((a, b) => size(b) - size(a) || a.name.localeCompare(b.name)))
const cards = computed(() => [
  { id: 'rare' as Part, icon: Hourglass, title: tr('Rarely used', 'Jarang dipakai'), note: tr('for 3 months or more', '3 bulan atau lebih'), value: String(rare.value.length), isEnabled: rare.value.length > 0 },
  { id: 'all' as Part, icon: LayoutGrid, title: tr('All apps', 'Semua app'), note: gigabytes(apps.value.reduce((sum, app) => sum + size(app), 0)), value: String(apps.value.length), isEnabled: apps.value.length > 0 },
  { id: 'largest' as Part, icon: ChartNoAxesColumn, title: tr('Largest', 'Terbesar'), note: bySize.value[0]?.name ?? '', value: bySize.value[0] ? gigabytes(size(bySize.value[0])) : undefined, isEnabled: apps.value.length > 0 },
])
const list = computed(() => ({
  rare: { title: tr('Rarely used', 'Jarang dipakai'), remark: tr('largest first', 'diurutkan dari yang terbesar'), apps: bySize.value.filter((app) => app.isRare) },
  all: { title: tr('All apps', 'Semua app'), remark: tr('by name', 'urut nama'), apps: [...apps.value].sort((a, b) => a.name.localeCompare(b.name)) },
  largest: { title: tr('Largest', 'Terbesar'), remark: tr('largest first', 'diurutkan dari yang terbesar'), apps: bySize.value },
})[part.value])

const panel = computed(() => {
  const ticked = uninstallItems.value
  const fade = (index: number) => color('violet', 1 - 0.65 * index / Math.max(ticked.length - 1, 1))
  const rest = total(ticked.slice(5))
  return {
    headline: ticked.length && !total(ticked) ? '?' : gigabytes(total(ticked)),
    caption: ticked.map((item) => item.name).join(', ') || tr('Nothing ticked yet', 'Belum ada yang dicentang'),
    bar: total(ticked) ? ticked.map((item, index) => ({ share: item.bytes, color: fade(index) })) : [{ share: 1, color: color('track') }],
    lines: [...ticked.slice(0, 5).map((item, index) => ({ name: item.name, color: fade(index), value: item.bytes ? gigabytes(item.bytes) : '?' })), ...(rest ? [{ name: tr('Others', 'Lainnya'), color: color('violet', 0.2), value: gigabytes(rest) }] : [])],
  }
})

/** Says what the date stands for, because Windows notes openings for only some apps. */
function sign(app: InstalledApp) {
  const open = app.isRunning ? tr(', still open', ', masih terbuka') : ''
  if (!app.lastSign || !app.evidence) return tr('no record of use', 'tidak ada catatan pemakaian') + open
  const when = new Date(app.lastSign * 1000).toDateString() === new Date().toDateString() ? tr('today', 'hari ini') : ago(app.lastSign)
  return { opened: tr(`opened ${when}`, `dibuka ${when}`), dataChanged: tr(`data changed ${when}`, `datanya berubah ${when}`), installed: tr(`installed ${when}`, `dipasang ${when}`) }[app.evidence] + open
}

/** The one app whose own button was pressed; the rest of the plan stays out of it. */
const asked = ref<PlanItem | null>(null)
function ask(app: InstalledApp) { asked.value = uninstallItem(app) }
function confirm(isPermanent: boolean) {
  const item = asked.value
  asked.value = null
  if (item) void runConfirmed([item], isPermanent)
}

function openSettings() {
  isSettingsFailed.value = false
  openAppSettings().catch(() => { isSettingsFailed.value = true })
}
</script>

<template>
  <ScreenHeader :title="title" :subtitle="tr('Nothing is ticked for you. Prune opens the app\'s own uninstaller.', 'Tidak ada yang tercentang otomatis. Prune membuka uninstaller bawaan app.')">
    <ScanButton v-if="state.installed" :is-busy="state.isScanningInstalled" :disabled="state.isRunningPlan" @scan="refreshInstalled" />
  </ScreenHeader>
  <p v-if="state.installedFailed" class="mb-8 text-amber">{{ tr('The list of apps could not be read. Try again.', 'Daftar app tidak bisa dibaca. Coba lagi.') }}
    <button type="button" class="font-semibold text-brand" @click="refreshInstalled">{{ tr('Try again', 'Coba lagi') }}</button></p>
  <p v-else-if="!state.installed" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Checking apps…', 'Memeriksa app…') }}</p>
  <template v-if="state.installed">
    <p v-if="isSettingsFailed" class="mb-6 text-[13px] text-amber">{{ tr('Settings did not open. You find the list in Settings, under Apps, Installed apps.', 'Pengaturan tidak terbuka. Daftarnya ada di Pengaturan, Aplikasi, Aplikasi terinstal.') }}</p>
    <ToolCards v-model="part" :cards="cards" class="mb-6" />
    <SplitView>
      <fieldset :disabled="state.isRunningPlan" class="mb-8">
        <GroupHeader :title="list.title" :remark="list.remark" />
        <p v-if="!list.apps.length" class="border-b border-line py-4 text-sm text-dim">{{ tr('No apps found.', 'Tidak ada app.') }}</p>
        <div v-for="app in list.apps" :key="app.id" class="flex h-[62px] items-center gap-3.5 border-b border-line">
          <label class="flex min-w-0 flex-1 items-center gap-3.5" :class="app.blocker ? 'cursor-default' : 'cursor-pointer'" :title="app.leftovers.join('\n')">
            <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="app.blocker !== null" :checked="!app.blocker && state.uninstall.has(app.id)" @change="toggleUninstall(app)" />
            <AppBadge :name="app.name" :size="36" />
            <span class="min-w-0"><span class="block truncate text-[15px] font-medium">{{ app.name }}</span><span class="block truncate text-[12.5px] text-dim">{{ sign(app) }}</span></span>
          </label>
          <button v-if="app.blocker" type="button" class="flex w-[132px] shrink-0 items-center gap-1 text-[13px] font-semibold text-brand wide:w-[170px]" @click="openSettings">{{ tr('Open Settings', 'Buka Pengaturan') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
          <span v-else-if="size(app)" class="hidden w-[170px] shrink-0 wide:block">
            <span class="flex h-1.5 gap-0.5 overflow-hidden rounded-full bg-track"><i class="rounded-full bg-violet" :style="{ width: `${app.appBytes / largest * 100}%` }" /><i class="rounded-full bg-violet/40" :style="{ width: `${app.leftoverBytes / largest * 100}%` }" /></span>
            <span class="mt-1.5 block truncate text-xs text-dim">{{ tr(`app ${gigabytes(app.appBytes)}, files ${gigabytes(app.leftoverBytes)}`, `app ${gigabytes(app.appBytes)}, sisa file ${gigabytes(app.leftoverBytes)}`) }}</span>
          </span>
          <span class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums" :title="size(app) ? undefined : tr('Its installer did not write down the size', 'Ukurannya tidak dicatat installer-nya')">{{ size(app) ? gigabytes(size(app)) : '?' }}</span>
          <button type="button" :disabled="app.blocker !== null || state.isRunningPlan || state.isScanning" class="h-8 shrink-0 whitespace-nowrap rounded-lg border border-line bg-white px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="ask(app)">Uninstall</button>
        </div>
      </fieldset>
      <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
        <Trash2 :size="14" class="mt-0.5 shrink-0" />
        <div class="space-y-1.5">
          <p>{{ tr('Uninstalling cannot be undone. Only the folders an app leaves in AppData go to the Recycle Bin, and their space comes back once you empty it.', 'Uninstall tidak bisa dibatalkan. Hanya folder yang ditinggalkan app di AppData yang masuk Recycle Bin, dan ruangnya kembali setelah kamu mengosongkannya.') }}</p>
          <p>{{ tr('Windows does not always note when an app was opened. Without a note, Prune uses the date its data last changed or the day it was installed.', 'Windows tidak selalu mencatat kapan app dibuka. Kalau tidak ada, Prune memakai tanggal datanya terakhir berubah atau hari app dipasang.') }}</p>
          <p>{{ tr('Apps from the Microsoft Store, drivers and parts that other apps need are not listed.', 'App dari Microsoft Store, driver, dan komponen yang dibutuhkan app lain tidak ditampilkan.') }}</p>
        </div>
      </div>
      <template #panel>
        <SidePanel :title="tr('Will be uninstalled', 'Akan di-uninstall')" v-bind="panel" :note="tr('Uninstalling cannot be undone. Only the leftover folders go to the Recycle Bin.', 'Uninstall tidak bisa dibatalkan. Hanya folder sisanya yang masuk Recycle Bin.')" />
      </template>
    </SplitView>
  </template>
  <PlanQuestion v-if="asked" :items="[asked]" @cancel="asked = null" @confirm="confirm" />
</template>
