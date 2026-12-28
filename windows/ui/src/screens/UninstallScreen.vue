<script setup lang="ts">
import { ArrowUpRight, ChartNoAxesColumn, Hourglass, LayoutGrid, LoaderCircle, Trash2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openAppSettings, type InstalledApp } from '../api'
import { color } from '../colors'
import AppBadge from '../components/AppBadge.vue'
import PlanQuestion from '../components/PlanQuestion.vue'
import ScanButton from '../components/ScanButton.vue'
import SegmentSwitch from '../components/SegmentSwitch.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { ago, counted, date, gigabytes, tr } from '../language'
import { refreshInstalled, runConfirmed, state, toggleUninstall, total, uninstallItem, uninstallItems, type PlanItem } from '../state'
import { isLinux } from '../system'

const isSettingsFailed = ref(false)
const apps = computed(() => state.installed ?? [])
const rare = computed(() => apps.value.filter((app) => app.isRare))
const size = (app: InstalledApp) => app.appBytes + app.leftoverBytes
const largest = computed(() => Math.max(...apps.value.map(size), 1))
const title = computed(() => {
  if (!state.installed) return isLinux ? tr('Apps', 'Aplikasi') : 'Uninstall'
  if (!rare.value.length) return counted(apps.value.length, 'app', 'app') + tr(' installed', ' terpasang')
  return `${counted(rare.value.length, 'rarely used app', 'app jarang dipakai')}, ${gigabytes(rare.value.reduce((sum, app) => sum + size(app), 0))}`
})
type Sort = 'size' | 'name' | 'installed'
const sort = ref<Sort>('size')
const sorts = computed((): [Sort, string][] => [['size', tr('Size', 'Ukuran')], ['name', tr('Name', 'Nama')], ...isLinux ? [] : [['installed', tr('Installed', 'Tanggal pasang')] as [Sort, string]]])
const byName = (a: InstalledApp, b: InstalledApp) => a.name.localeCompare(b.name)
const orders: Record<Sort, (a: InstalledApp, b: InstalledApp) => number> = {
  size: (a, b) => size(b) - size(a) || byName(a, b),
  name: byName,
  // The newest first; without a date at the end.
  installed: (a, b) => (b.installedAt ?? 0) - (a.installedAt ?? 0) || byName(a, b),
}
type Part = 'rare' | 'all' | 'largest'
const chosen = ref<Part>('rare')
/** Without rarely used apps their card is off, so all of them show. */
const part = computed<Part>({ get: () => chosen.value === 'rare' && !rare.value.length ? 'all' : chosen.value, set: (value) => { chosen.value = value; sort.value = value === 'all' ? 'name' : 'size' } })
const bySize = computed(() => [...apps.value].sort(orders.size))
const cards = computed(() => [
  ...isLinux ? [] : [{ id: 'rare' as Part, icon: Hourglass, title: tr('Rarely used', 'Jarang dipakai'), note: tr('for 3 months or more', '3 bulan atau lebih'), value: String(rare.value.length), isEnabled: rare.value.length > 0 }],
  { id: 'all' as Part, icon: LayoutGrid, title: tr('All apps', 'Semua app'), note: gigabytes(apps.value.reduce((sum, app) => sum + size(app), 0)), value: String(apps.value.length), isEnabled: apps.value.length > 0 },
  { id: 'largest' as Part, icon: ChartNoAxesColumn, title: tr('Largest', 'Terbesar'), note: bySize.value[0]?.name ?? '', value: bySize.value[0] ? gigabytes(size(bySize.value[0])) : undefined, isEnabled: apps.value.length > 0 },
])
const list = computed(() => ({
  title: { rare: tr('Rarely used', 'Jarang dipakai'), all: tr('All apps', 'Semua app'), largest: tr('Largest', 'Terbesar') }[part.value],
  apps: apps.value.filter((app) => part.value !== 'rare' || app.isRare).sort(orders[sort.value]),
}))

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
  if (isLinux) return app.isRunning ? tr('open now', 'sedang terbuka') : ''
  if (!app.lastSign || !app.evidence) return tr('no record of use', 'tidak ada catatan pemakaian') + open
  const when = new Date(app.lastSign * 1000).toDateString() === new Date().toDateString() ? tr('today', 'hari ini') : ago(app.lastSign)
  return { opened: tr(`opened ${when}`, `dibuka ${when}`), dataChanged: tr(`data changed ${when}`, `datanya berubah ${when}`), installed: tr(`installed ${when}`, `dipasang ${when}`) }[app.evidence] + open
}

const installedOn = (app: InstalledApp) => app.installedAt ? tr(`installed ${date(app.installedAt)}`, `dipasang ${date(app.installedAt)}`) : tr('no install date', 'tanggal pasang tidak tercatat')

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
  <ScreenHeader :title="title" :subtitle="isLinux ? tr('See how much room your apps take. Removing one is done in your app store.', 'Lihat berapa ruang yang dipakai app kamu. Menghapusnya lewat toko aplikasi.') : tr('Nothing is ticked for you. Prune opens the app\'s own uninstaller.', 'Tidak ada yang tercentang otomatis. Prune membuka uninstaller bawaan app.')">
    <ScanButton v-if="state.installed" :is-busy="state.isScanningInstalled" :disabled="state.isRunningPlan" @scan="refreshInstalled" />
  </ScreenHeader>
  <p v-if="state.installedFailed" class="mb-8 text-amber">{{ tr('The list of apps could not be read. Try again.', 'Daftar app tidak bisa dibaca. Coba lagi.') }}
    <button type="button" class="font-semibold text-accent" @click="refreshInstalled">{{ tr('Try again', 'Coba lagi') }}</button></p>
  <p v-else-if="!state.installed" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Checking apps…', 'Memeriksa app…') }}</p>
  <template v-if="state.installed">
    <p v-if="isSettingsFailed" class="mb-6 text-[13px] text-amber">{{ isLinux ? tr('No app store was found on this PC. Remove the app the way you installed it.', 'Toko aplikasi tidak ditemukan di PC ini. Hapus app dengan cara yang sama seperti waktu memasangnya.') : tr('Settings did not open. You find the list in Settings, under Apps, Installed apps.', 'Pengaturan tidak terbuka. Daftarnya ada di Pengaturan, Aplikasi, Aplikasi terinstal.') }}</p>
    <ToolCards v-model="part" :cards="cards" class="mb-6" />
    <SplitView>
      <fieldset :disabled="state.isRunningPlan" class="mb-8">
        <div class="flex items-center justify-between gap-4 border-b-[1.5px] border-ink/85 pb-2.5">
          <h2 class="truncate text-[15px] font-semibold">{{ list.title }}</h2>
          <span class="flex items-center gap-2.5 text-[13px] text-dim">{{ tr('Sort by', 'Urutkan') }}<SegmentSwitch v-model="sort" :label="tr('Sort by', 'Urutkan')" :options="sorts" /></span>
        </div>
        <p v-if="!list.apps.length" class="border-b border-line py-4 text-sm text-dim">{{ tr('No apps found.', 'Tidak ada app.') }}</p>
        <div v-for="app in list.apps" :key="app.id" class="flex h-[62px] items-center gap-3.5 border-b border-line">
          <label class="flex min-w-0 flex-1 items-center gap-3.5" :class="app.blocker ? 'cursor-default' : 'cursor-pointer'" :title="app.leftovers.join('\n')">
            <input v-if="!isLinux" type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="app.blocker !== null" :checked="!app.blocker && state.uninstall.has(app.id)" @change="toggleUninstall(app)" />
            <AppBadge :app="app" :size="36" />
            <span class="min-w-0"><span class="block truncate text-[15px] font-medium">{{ app.name }}</span><span class="block truncate text-[12.5px] text-dim">{{ sort === 'installed' ? installedOn(app) : sign(app) }}</span></span>
          </label>
          <button v-if="app.blocker === 'noUninstaller'" type="button" class="flex w-[132px] shrink-0 items-center gap-1 text-[13px] font-semibold text-accent wide:w-[170px]" @click="openSettings">{{ tr('Open Settings', 'Buka Pengaturan') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
          <span v-else-if="size(app)" class="hidden w-[170px] shrink-0 wide:block">
            <span class="flex h-1.5 gap-0.5 overflow-hidden rounded-full bg-track"><i class="rounded-full bg-violet" :style="{ width: `${app.appBytes / largest * 100}%` }" /><i class="rounded-full bg-violet/40" :style="{ width: `${app.leftoverBytes / largest * 100}%` }" /></span>
            <span v-if="!isLinux" class="mt-1.5 block truncate text-xs text-dim">{{ tr(`app ${gigabytes(app.appBytes)}, files ${gigabytes(app.leftoverBytes)}`, `app ${gigabytes(app.appBytes)}, sisa file ${gigabytes(app.leftoverBytes)}`) }}</span>
          </span>
          <span class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums" :title="size(app) ? undefined : tr('Its installer did not write down the size', 'Ukurannya tidak dicatat installer-nya')">{{ size(app) ? gigabytes(size(app)) : '?' }}</span>
          <button v-if="!isLinux" type="button" :disabled="app.blocker !== null || state.isRunningPlan || state.isScanning" class="h-8 shrink-0 whitespace-nowrap rounded-lg border border-line bg-surface px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="ask(app)">Uninstall</button>
        </div>
      </fieldset>
      <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
        <Trash2 :size="14" class="mt-0.5 shrink-0" />
        <div v-if="isLinux" class="space-y-1.5">
          <p>{{ tr('Prune does not remove apps on Linux yet. It takes a password, and other apps can depend on them.', 'Di Linux Prune belum bisa menghapus app. Butuh kata sandi, dan app lain bisa bergantung padanya.') }}</p>
          <button type="button" class="flex items-center gap-1 font-semibold text-accent" @click="openSettings">{{ tr('Open the app store', 'Buka toko aplikasi') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
        </div>
        <div v-else class="space-y-1.5">
          <p>{{ tr('Uninstalling cannot be undone. What an app leaves behind is listed before anything runs, and what you leave ticked goes to the Recycle Bin.', 'Uninstall tidak bisa dibatalkan. Folder yang ditinggalkan app ditampilkan dulu sebelum apa pun dijalankan, dan yang tetap dicentang masuk Recycle Bin.') }}</p>
          <p>{{ tr('Windows does not always note when an app was opened. Without a note, Prune uses the date its data last changed or the day it was installed.', 'Windows tidak selalu mencatat kapan app dibuka. Kalau tidak ada, Prune memakai tanggal datanya terakhir berubah atau hari app dipasang.') }}</p>
          <p>{{ tr('Apps from the Microsoft Store, drivers and parts that other apps need are not listed.', 'App dari Microsoft Store, driver, dan komponen yang dibutuhkan app lain tidak ditampilkan.') }}</p>
        </div>
      </div>
      <template v-if="!isLinux" #panel>
        <SidePanel :title="tr('Will be uninstalled', 'Akan di-uninstall')" v-bind="panel" :note="tr('Uninstalling cannot be undone. Only the leftover folders go to the Recycle Bin.', 'Uninstall tidak bisa dibatalkan. Hanya folder sisanya yang masuk Recycle Bin.')" />
      </template>
    </SplitView>
  </template>
  <PlanQuestion v-if="asked" :items="[asked]" @cancel="asked = null" @confirm="confirm" />
</template>
