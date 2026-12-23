<script setup lang="ts">
import { AppWindow, ArrowUpRight, LoaderCircle, RotateCw, Trash2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openAppSettings, type InstalledApp } from '../api'
import { ago, counted, gigabytes, tr } from '../language'
import { refreshInstalled, state, toggleUninstall } from '../state'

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
const groups = computed(() => [
  { title: tr('Rarely used', 'Jarang dipakai'), remark: tr('largest first', 'diurutkan dari yang terbesar'), apps: rare.value, empty: tr('No app is known to have gone unused for three months.', 'Tidak ada app yang tiga bulan terakhir tanpa tanda pemakaian.') },
  { title: tr('Other apps', 'App lainnya'), remark: '', apps: apps.value.filter((app) => !app.isRare), empty: tr('No other apps.', 'Tidak ada app lain.') },
])

/** Says what the date stands for, because Windows notes openings for only some apps. */
function sign(app: InstalledApp) {
  if (!app.lastSign || !app.evidence) return tr('no record of use', 'tidak ada catatan pemakaian')
  const when = new Date(app.lastSign * 1000).toDateString() === new Date().toDateString() ? tr('today', 'hari ini') : ago(app.lastSign)
  return { opened: tr(`opened ${when}`, `dibuka ${when}`), dataChanged: tr(`data changed ${when}`, `datanya berubah ${when}`), installed: tr(`installed ${when}`, `dipasang ${when}`) }[app.evidence]
}

function openSettings() {
  isSettingsFailed.value = false
  openAppSettings().catch(() => { isSettingsFailed.value = true })
}
</script>

<template>
  <header class="mb-8">
    <div class="flex items-center justify-between gap-4">
      <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ title }}</h1>
      <button v-if="state.installed" type="button" :disabled="state.isScanningInstalled || state.isRunningPlan" class="flex h-8 shrink-0 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="refreshInstalled">
        <component :is="state.isScanningInstalled ? LoaderCircle : RotateCw" :size="14" :class="{ 'animate-spin': state.isScanningInstalled }" />{{ tr('Scan again', 'Pindai ulang') }}
      </button>
    </div>
    <p class="mt-1.5 text-[15px] text-dim">{{ tr("Nothing is ticked for you. Prune opens the app's own uninstaller and then tidies up what it leaves behind.", 'Tidak ada yang tercentang otomatis. Prune membuka uninstaller bawaan app, lalu merapikan sisa filenya.') }}</p>
  </header>
  <p v-if="state.installedFailed" class="mb-8 text-amber">{{ tr('The list of apps could not be read. Try again.', 'Daftar app tidak bisa dibaca. Coba lagi.') }}
    <button type="button" class="font-semibold text-brand" @click="refreshInstalled">{{ tr('Try again', 'Coba lagi') }}</button></p>
  <p v-else-if="!state.installed" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Checking apps…', 'Memeriksa app…') }}</p>
  <template v-if="state.installed">
    <p v-if="isSettingsFailed" class="mb-6 text-[13px] text-amber">{{ tr('Settings did not open. You find the list in Settings, under Apps, Installed apps.', 'Pengaturan tidak terbuka. Daftarnya ada di Pengaturan, Aplikasi, Aplikasi terinstal.') }}</p>
    <fieldset :disabled="state.isRunningPlan">
      <section v-for="group in groups" :key="group.title" class="mb-8">
        <h2 class="flex justify-between gap-4 border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">{{ group.title }}<span v-if="group.apps.length" class="text-[13px] font-normal text-dim">{{ group.remark }}</span></h2>
        <p v-if="!group.apps.length" class="border-b border-line py-4 text-sm text-dim">{{ group.empty }}</p>
        <div v-for="app in group.apps" :key="app.id" class="flex h-[62px] items-center gap-3.5 border-b border-line">
          <label class="flex min-w-0 flex-1 items-center gap-3.5" :class="app.blocker ? 'cursor-default' : 'cursor-pointer'" :title="app.leftovers.join('\n')">
            <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="app.blocker !== null" :checked="!app.blocker && state.uninstall.has(app.id)" @change="toggleUninstall(app)" />
            <AppWindow :size="22" :stroke-width="1.5" class="shrink-0 text-dim" />
            <span class="min-w-0"><span class="block truncate text-[15px] font-medium">{{ app.name }}</span><span class="block truncate text-[12.5px] text-dim">{{ sign(app) }}</span></span>
          </label>
          <span v-if="app.blocker === 'running'" class="w-[132px] shrink-0 text-[13px] text-dim min-[1320px]:w-[170px]">{{ tr('still running', 'masih berjalan') }}</span>
          <button v-else-if="app.blocker" type="button" class="flex w-[132px] shrink-0 items-center gap-1 text-[13px] font-semibold text-brand min-[1320px]:w-[170px]" @click="openSettings">{{ tr('Open Settings', 'Buka Pengaturan') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
          <span v-else-if="size(app)" class="hidden w-[170px] shrink-0 min-[1320px]:block">
            <span class="flex h-1.5 gap-0.5 overflow-hidden rounded-full bg-track"><i class="rounded-full bg-ink" :style="{ width: `${app.appBytes / largest * 100}%` }" /><i class="rounded-full bg-faint" :style="{ width: `${app.leftoverBytes / largest * 100}%` }" /></span>
            <span class="mt-1.5 block truncate text-xs text-dim">{{ tr(`app ${gigabytes(app.appBytes)}, files ${gigabytes(app.leftoverBytes)}`, `app ${gigabytes(app.appBytes)}, sisa file ${gigabytes(app.leftoverBytes)}`) }}</span>
          </span>
          <span class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums" :title="size(app) ? undefined : tr('Its installer did not write down the size', 'Ukurannya tidak dicatat installer-nya')">{{ size(app) ? gigabytes(size(app)) : '?' }}</span>
        </div>
      </section>
    </fieldset>
    <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
      <Trash2 :size="14" class="mt-0.5 shrink-0" />
      <div class="space-y-1.5">
        <p>{{ tr('Uninstalling cannot be undone. Only the folders an app leaves in AppData go to the Recycle Bin, and their space comes back once you empty it.', 'Uninstall tidak bisa dibatalkan. Hanya folder yang ditinggalkan app di AppData yang masuk Recycle Bin, dan ruangnya kembali setelah kamu mengosongkannya.') }}</p>
        <p>{{ tr('Windows does not always note when an app was opened. Without a note, Prune uses the date its data last changed or the day it was installed.', 'Windows tidak selalu mencatat kapan app dibuka. Kalau tidak ada, Prune memakai tanggal datanya terakhir berubah atau hari app dipasang.') }}</p>
        <p>{{ tr('Apps from the Microsoft Store, drivers and parts that other apps need are not listed.', 'App dari Microsoft Store, driver, dan komponen yang dibutuhkan app lain tidak ditampilkan.') }}</p>
      </div>
    </div>
  </template>
</template>
