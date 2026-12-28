<script setup lang="ts">
import { ArrowUpRight, FolderOpen, Globe, Info, LoaderCircle } from 'lucide-vue-next'
import { computed, onMounted, ref } from 'vue'
import { openStartupItem, openStartupList, type StartupItem } from '../api'
import { counted, tr } from '../language'
import { refreshStartup, state } from '../state'
import AppBadge from './AppBadge.vue'
import GroupHeader from './GroupHeader.vue'
import { isLinux } from '../system'

/** What opens together with Windows. Prune shows it; switching off is done in Windows' settings. */
onMounted(refreshStartup)
const problem = ref('')
/** Those that really start come first. */
const items = computed(() => [...(state.startup ?? [])].sort((a, b) => Number(b.isOn && !b.isMissing) - Number(a.isOn && !a.isMissing)))
const starting = computed(() => items.value.filter((item) => item.isOn && !item.isMissing).length)

const about = (item: StartupItem) => item.isMissing ? tr('its file is gone, so nothing starts', 'filenya sudah tidak ada, jadi tidak ada yang menyala')
  : [item.maker ?? item.command, ...(item.isForEveryone ? [tr('for every user', 'untuk semua pengguna')] : [])].join(', ')
const actions = computed(() => [
  { id: 'folder' as const, icon: FolderOpen, name: tr('Open file location', 'Buka lokasi file'), needsFile: true },
  ...isLinux ? [] : [{ id: 'properties' as const, icon: Info, name: tr('Properties', 'Properti'), needsFile: true }],
  { id: 'web' as const, icon: Globe, name: tr('Search online for its name', 'Cari namanya di internet'), needsFile: false },
])

function look(item: StartupItem, action: 'folder' | 'properties' | 'web') {
  problem.value = ''
  openStartupItem(item.id, action).catch(() => { problem.value = tr(`Windows could not open that for ${item.name}.`, `Windows tidak bisa membukanya untuk ${item.name}.`) })
}
function openSettings() {
  problem.value = ''
  openStartupList().catch(() => { problem.value = isLinux ? tr('It did not open. Look for Startup Applications in your app menu.', 'Tidak terbuka. Cari Startup Applications di menu aplikasi kamu.') : tr('The page did not open. You find it in Settings, under Apps, Startup.', 'Halamannya tidak terbuka. Kamu bisa menemukannya di Pengaturan, Aplikasi, Startup.') })
}
</script>

<template>
  <section>
    <GroupHeader :title="tr('Opens when your PC starts', 'Ikut menyala saat PC dinyalakan')" :remark="state.startup ? counted(starting, 'program', 'program') : ''" />
    <div class="flex items-center gap-5 border-b border-line py-3.5 text-sm">
      <p class="flex-1 text-dim">{{ isLinux ? tr('The more programs open by themselves, the longer your PC takes to start. You turn them off in the startup settings of your desktop.', 'Makin banyak program yang terbuka sendiri, makin lama PC menyala. Mematikannya lewat pengaturan startup di desktop kamu.') : tr('The more programs open by themselves, the longer your PC takes to start. You turn them off in Windows Settings.', 'Makin banyak program yang terbuka sendiri, makin lama PC menyala. Mematikannya lewat Pengaturan Windows.') }}</p>
      <button type="button" class="flex shrink-0 items-center gap-1.5 text-[13px] font-semibold text-accent" @click="openSettings">{{ tr('Turn off in Settings', 'Matikan di Pengaturan') }}<ArrowUpRight :size="13" :stroke-width="2.5" /></button>
    </div>
    <p v-if="problem" role="alert" class="border-b border-line py-3 text-[13px] text-amber">{{ problem }}</p>
    <p v-if="state.startupFailed" class="py-4 text-sm text-amber">{{ tr('The list could not be read.', 'Daftarnya tidak bisa dibaca.') }} <button type="button" class="font-semibold text-accent" @click="refreshStartup">{{ tr('Try again', 'Coba lagi') }}</button></p>
    <p v-else-if="!state.startup" class="flex items-center gap-2.5 py-4 text-sm text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading the list…', 'Membaca daftarnya…') }}</p>
    <p v-else-if="!items.length" class="border-b border-line py-4 text-sm text-dim">{{ tr('No program opens by itself.', 'Tidak ada program yang terbuka sendiri.') }}</p>
    <div v-for="item in items" :key="item.id" class="flex h-[62px] items-center gap-3.5 border-b border-line">
      <AppBadge :app="item" :size="36" :class="{ 'opacity-45': !item.isOn || item.isMissing }" />
      <span class="min-w-0 flex-1" :title="item.command"><span class="block truncate text-[15px] font-medium">{{ item.name }}</span><span class="block truncate text-[12.5px]" :class="item.isMissing ? 'text-amber' : 'text-dim'">{{ about(item) }}</span></span>
      <span class="w-[74px] shrink-0 rounded-full py-1 text-center text-[12.5px] font-medium" :class="item.isMissing ? 'bg-amber/12 text-amber' : item.isOn ? 'bg-green/12 text-green' : 'bg-selected text-dim'">{{ item.isMissing ? tr('Missing', 'Hilang') : item.isOn ? tr('On', 'Aktif') : tr('Off', 'Mati') }}</span>
      <span class="flex shrink-0 gap-1.5">
        <button v-for="action in actions" :key="action.id" type="button" :disabled="action.needsFile && !item.file" :title="action.name" :aria-label="`${action.name}: ${item.name}`" class="grid size-8 place-items-center rounded-lg border border-line bg-surface hover:bg-rail disabled:opacity-45" @click="look(item, action.id)"><component :is="action.icon" :size="15" /></button>
      </span>
    </div>
    <p class="mt-5 rounded-lg bg-rail p-4 text-[13px] text-dim">{{ isLinux ? tr('Services can start by themselves too. They are not listed here. Searching online sends only the name of the program to Google, in your browser.', 'Layanan juga bisa menyala sendiri, tapi tidak ada di daftar ini. Pencarian di internet hanya mengirim nama program ke Google, lewat browser kamu.') : tr('Services, scheduled tasks and Microsoft Store apps can start by themselves too. They are not listed here. Searching online sends only the name and the maker of the program to Google, in your browser.', 'Layanan, tugas terjadwal, dan app Microsoft Store juga bisa menyala sendiri, tapi tidak ada di daftar ini. Pencarian di internet hanya mengirim nama program dan pembuatnya ke Google, lewat browser kamu.') }}</p>
  </section>
</template>
