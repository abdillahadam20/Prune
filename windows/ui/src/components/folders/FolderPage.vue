<script setup lang="ts">
import { Check, ChevronLeft, FolderOpen, LayoutGrid, Layers, List, LoaderCircle, RotateCw, Search, Undo2, X } from 'lucide-vue-next'
import { computed, onMounted, onUnmounted, ref, watch } from 'vue'
import { showEntry, type FolderEntry, type FolderGroup, type FolderKind } from '../../api'
import { browser, contentsOf, goBack, isTicked, openFolder, readContents, setKind, setLook, setOrder, type Order } from '../../browser'
import { keyOf } from '../../system'
import { color } from '../../colors'
import { about, byKind, bytesOf, fileGroups, kinds, lastChanged, whyNot } from '../../files'
import { progress, setFinished } from '../../folders'
import { counted, gigabytes, month, tr } from '../../language'
import { allFolders, state, tick } from '../../state'
import { folderName } from '../../wording'
import ScreenHeader from '../ScreenHeader.vue'
import SegmentSwitch from '../SegmentSwitch.vue'
import SidePanel from '../SidePanel.vue'
import SplitView from '../SplitView.vue'
import ToolCards from '../ToolCards.vue'
import EntryGrid from './EntryGrid.vue'
import EntryList from './EntryList.vue'
import FilePreview from './FilePreview.vue'
import GroupCard from './GroupCard.vue'

/** Everything in one folder. Prune groups it first, so the user picks a group instead of going through every file. */
const props = defineProps<{ folder: string }>()
const contents = computed(() => contentsOf(props.folder))
const entries = computed(() => contents.value?.entries ?? [])
const isReading = computed(() => browser.reading.has(keyOf(props.folder)))
/** Set when Prune also lists this folder as work. */
const work = computed(() => allFolders.value.find((folder) => keyOf(folder.path) === keyOf(props.folder)))
const isFinished = computed(() => !!work.value && progress(work.value) === 'finished')
const backTitle = computed(() => {
  if (browser.group) return tr('All groups in ', 'Semua kelompok di ') + folderName(props.folder)
  const before = browser.path.at(-2)
  return before ? folderName(before) : tr('All work', 'Semua pekerjaan')
})

const kindCards = computed(() => [
  { id: 'all' as FolderKind | 'all', icon: Layers, title: tr('All', 'Semua'), note: gigabytes(bytesOf(entries.value)), value: String(entries.value.length) },
  ...byKind(entries.value).map(({ kind, count, bytes }) => ({ id: kind as FolderKind | 'all', icon: kinds[kind].icon, title: kinds[kind].title(), note: gigabytes(bytes), value: String(count) })),
])
watch(kindCards, (now) => { if (!now.some((card) => card.id === browser.kind)) setKind('all') })
const kind = computed({ get: () => browser.kind, set: setKind })

const ofKind = computed(() => entries.value.filter((entry) => browser.kind === 'all' || entry.kind === browser.kind))
const groups = computed(() => (Object.keys(fileGroups) as FolderGroup[]).map((group) => ({ group, entries: ofKind.value.filter((entry) => entry.group === group) })).filter((group) => group.entries.length))
const hasGroups = computed(() => groups.value.some(({ group }) => group !== 'rest'))
const orders = computed((): [Order, string][] => [...(hasGroups.value ? [['groups', tr('Groups', 'Kelompok')] as [Order, string]] : []), ['biggest', tr('Biggest', 'Terbesar')], ['oldest', tr('Oldest', 'Terlama')], ['name', tr('Name', 'Nama')]])
const order = computed({ get: () => (browser.order === 'groups' && !hasGroups.value ? 'biggest' : browser.order), set: setOrder })
const query = computed(() => browser.query.trim().toLowerCase())
const openGroup = computed(() => (query.value ? null : browser.group))
const showsGroups = computed(() => order.value === 'groups' && !browser.group && !query.value)

const listed = computed(() => {
  const shown = ofKind.value.filter((entry) => query.value ? folderName(entry.path).toLowerCase().includes(query.value) : !browser.group || entry.group === browser.group)
  if (order.value === 'oldest') return [...shown].sort((a, b) => a.touchedAt - b.touchedAt)
  return order.value === 'name' ? [...shown].sort((a, b) => folderName(a.path).localeCompare(folderName(b.path), undefined, { numeric: true })) : shown
})
/** Oldest first is easier to read with the months above it, unless nearly every file has a month of its own. */
const sections = computed(() => {
  const months: { title: string; entries: FolderEntry[] }[] = []
  if (order.value === 'oldest') {
    for (const entry of listed.value) {
      const title = month(entry.touchedAt)
      if (months.at(-1)?.title === title) months.at(-1)!.entries.push(entry)
      else months.push({ title, entries: [entry] })
    }
  }
  return months.length && listed.value.length >= months.length * 3 ? months : [{ title: '', entries: listed.value }]
})
const free = computed(() => listed.value.filter((entry) => !entry.blocker))
const isAll = computed(() => free.value.length > 0 && free.value.every(isTicked))
// What nothing speaks against is for the user to go through.
const offersAll = computed(() => free.value.length > 0 && openGroup.value !== 'rest' && (!!openGroup.value || browser.kind !== 'all' || !!query.value))

const panel = computed(() => {
  const ticked = [...browser.ticked.values()]
  const parts = byKind(ticked).sort((a, b) => b.bytes - a.bytes)
  return {
    headline: gigabytes(bytesOf(ticked)),
    caption: ticked.length ? counted(ticked.length, 'item', 'file atau folder') : tr('Nothing ticked yet', 'Belum ada yang dicentang'),
    bar: parts.length ? parts.map(({ kind, bytes }) => ({ share: bytes, color: color(kinds[kind].tint) })) : [{ share: 1, color: color('track') }],
    lines: parts.map(({ kind, count, bytes }) => ({ name: `${kinds[kind].title()}, ${count}`, color: color(kinds[kind].tint), value: gigabytes(bytes) })),
  }
})

const problem = ref(false)
const show = (path: string, inside: boolean) => showEntry(path, inside).then(() => { problem.value = false }, () => { problem.value = true })
function open(entry: FolderEntry) {
  if (entry.kind === 'folder') openFolder(entry.path)
  else browser.shown = browser.shown?.path === entry.path ? null : entry
}
/** Escape belongs to whatever is open on top of the page first. */
function onKey(event: KeyboardEvent) {
  if (event.key !== 'Escape' || document.querySelector('dialog[open], [aria-expanded="true"]')) return
  if (browser.query) browser.query = ''
  else if (browser.shown) browser.shown = null
  else goBack()
}
onMounted(() => window.addEventListener('keydown', onKey, true))
onUnmounted(() => window.removeEventListener('keydown', onKey, true))
const plain = 'flex h-8 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium whitespace-nowrap hover:bg-rail disabled:opacity-45'
</script>

<template>
  <button type="button" class="mb-3 flex max-w-full items-center gap-1.5 text-[13px] font-medium text-accent hover:underline" @click="goBack"><ChevronLeft :size="15" class="shrink-0" /><span class="truncate">{{ backTitle }}</span></button>
  <ScreenHeader :title="folderName(folder)" :subtitle="contents ? `${counted(entries.length, 'item', 'isi')}, ${gigabytes(bytesOf(entries))}` : ''">
    <button v-if="work" type="button" :class="plain" @click="setFinished(work, !isFinished)"><component :is="isFinished ? Undo2 : Check" :size="14" />{{ isFinished ? tr('Not finished', 'Belum selesai') : tr('Mark as finished', 'Tandai selesai') }}</button>
    <button type="button" :class="plain" @click="show(folder, true)"><FolderOpen :size="14" />{{ tr('Open in File Explorer', 'Buka di File Explorer') }}</button>
    <button type="button" :class="plain" :disabled="isReading" :title="tr('Read again', 'Baca ulang')" :aria-label="tr('Read again', 'Baca ulang')" @click="readContents(folder)"><RotateCw :size="14" :class="{ 'animate-spin': isReading }" /></button>
  </ScreenHeader>
  <p v-if="problem" role="alert" class="mb-5 text-[13px] text-amber">{{ tr('It could not be shown. It may have been moved.', 'Tidak bisa ditampilkan. Mungkin sudah dipindah.') }}</p>
  <p v-if="!contents" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading this folder and comparing files…', 'Membaca folder ini dan membandingkan file…') }}</p>
  <p v-else-if="!entries.length" class="max-w-[560px] text-dim">{{ contents.isReadable ? tr('This folder is empty.', 'Folder ini kosong.') : tr('Prune cannot read this folder. It was moved, its disk is not connected, or Windows does not allow it.', 'Folder ini tidak bisa dibaca. Mungkin sudah dipindah, disknya belum tersambung, atau Windows tidak mengizinkan.') }}</p>
  <template v-else>
    <ToolCards v-model="kind" :cards="kindCards" class="mb-6" />
    <SplitView>
      <div class="mb-[18px] flex items-center gap-2.5">
        <SegmentSwitch v-model="order" :label="tr('Order', 'Urutan')" :options="orders" class="[&>button]:min-w-[82px]" />
        <label class="ml-auto flex h-8 w-[210px] items-center gap-[7px] rounded-lg border border-line px-2.5 text-[13px] focus-within:border-accent"><Search :size="13" class="shrink-0 text-dim" /><input v-model="browser.query" type="text" :placeholder="tr('Search by name', 'Cari nama file')" :aria-label="tr('Search by name', 'Cari nama file')" class="min-w-0 flex-1 bg-transparent outline-none placeholder:text-dim" /></label>
        <div v-if="!showsGroups" role="group" :aria-label="tr('View', 'Tampilan')" class="flex gap-0.5 rounded-[9px] bg-selected p-[3px]">
          <button v-for="look in ([{ id: 'grid', icon: LayoutGrid, name: 'Grid' }, { id: 'list', icon: List, name: tr('List', 'Daftar') }] as const)" :key="look.id" type="button" :title="look.name" :aria-label="look.name" :aria-pressed="browser.look === look.id" class="grid h-[26px] w-[34px] place-items-center rounded-[6.5px]" :class="browser.look === look.id ? 'bg-raised shadow-sm' : 'text-dim'" @click="setLook(look.id)"><component :is="look.icon" :size="15" /></button>
        </div>
      </div>
      <div v-if="showsGroups" class="grid grid-cols-3 gap-3.5"><GroupCard v-for="group in groups" :key="group.group" v-bind="group" /></div>
      <template v-else>
        <div v-if="openGroup || offersAll" class="mb-[18px] flex items-center justify-between gap-3">
          <div v-if="openGroup"><h2 class="text-[17px] font-semibold">{{ fileGroups[openGroup].title() }}</h2><p class="mt-0.5 text-[13px] text-dim">{{ fileGroups[openGroup].reason() }}</p></div>
          <button v-if="offersAll" type="button" :disabled="state.isRunningPlan" class="flex h-8 shrink-0 items-center gap-1.5 rounded-lg px-3 text-[13px] font-medium disabled:opacity-45" :class="isAll ? 'border border-line hover:bg-rail' : 'bg-accent/12 text-accent'" @click="tick(free, !isAll)"><component :is="isAll ? X : Check" :size="14" />{{ isAll ? tr('Untick all', 'Lepas semua centang') : tr('Tick all ', 'Centang semua ') + free.length }}</button>
        </div>
        <p v-if="!listed.length" class="text-dim">{{ tr('Nothing here matches.', 'Tidak ada yang cocok.') }}</p>
        <section v-for="section in sections" :key="section.title" class="mb-6">
          <h2 v-if="section.title" class="mb-2.5 text-sm font-semibold">{{ section.title }}<span class="ml-2 text-[12.5px] font-normal text-dim">{{ counted(section.entries.length, 'item', 'isi') }}, {{ gigabytes(bytesOf(section.entries)) }}</span></h2>
          <component :is="browser.look === 'grid' ? EntryGrid : EntryList" :entries="section.entries" @open="open" />
        </section>
      </template>
      <template #panel>
        <div class="sticky top-0 space-y-3.5">
          <section v-if="browser.shown" class="rounded-2xl bg-rail p-4">
            <FilePreview :entry="browser.shown" :symbol-size="54" is-large class="h-[190px] w-full rounded-[10px]" />
            <h2 class="mt-2.5 line-clamp-2 text-[15px] font-semibold break-words">{{ folderName(browser.shown.path) }}</h2>
            <p class="mt-0.5 text-[13px] text-dim">{{ gigabytes(browser.shown.bytes) }}, {{ lastChanged(browser.shown) }}</p>
            <p class="text-[13px] text-dim">{{ whyNot(browser.shown) ?? about(browser.shown) }}</p>
            <button type="button" class="mt-2.5 bg-surface" :class="plain" @click="show(browser.shown.path, false)"><FolderOpen :size="14" />{{ tr('Show in File Explorer', 'Tampilkan di File Explorer') }}</button>
          </section>
          <SidePanel :title="tr('What you picked', 'Yang kamu pilih')" v-bind="panel" :note="tr('Prune ticks nothing here for you. You choose next: the Recycle Bin, or delete for good.', 'Prune tidak mencentang apa pun di sini. Nanti kamu pilih: ke Recycle Bin atau hapus permanen.')" />
        </div>
      </template>
    </SplitView>
  </template>
</template>
