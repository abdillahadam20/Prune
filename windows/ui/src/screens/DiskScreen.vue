<script setup lang="ts">
import { ArrowRight, ChevronLeft, Folder, Grid2x2, LoaderCircle, RotateCw, Ruler, ScanSearch, SquareStack, Wrench } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { color } from '../colors'
import DriveStrip from '../components/disk/DriveStrip.vue'
import DiskParts from '../components/disk/DiskParts.vue'
import DiskRows from '../components/disk/DiskRows.vue'
import DiskTiles from '../components/disk/DiskTiles.vue'
import ScanButton from '../components/ScanButton.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { advice, close, current, currentParts, currentPath, disk, folderBytes, groupOf, groups, join, measure, name, open, shares, show, total, up, type DiskGroup } from '../disk'
import { gigabytes, tr } from '../language'
import { isLinux } from '../system'

type Card = 'map' | 'largest' | 'tools'
const card = ref<Card>('map')
const folders = computed(() => disk.folders ?? [])
const tools = computed(() => folders.value.filter((folder) => folder.kind === 'tool'))
const size = computed(() => gigabytes(total(folders.value)))

const title = computed(() => (disk.folders ? tr(`${size.value} in the folders that fill the disk`, `${size.value} di folder yang memenuhi disk`) : tr('Disk map', 'Jelajah disk')))
const subtitle = computed(() => (disk.folders
  ? tr('Prune only shows them. You decide what may go.', 'Prune hanya menampilkannya. Kamu yang menentukan apa yang boleh dihapus.')
  : tr('Windows shows no size for these folders, but they can hold a lot.', 'Windows tidak menunjukkan ukuran folder ini, padahal isinya bisa besar.')))
const cards = computed(() => [
  { id: 'map' as Card, icon: Grid2x2, title: tr('Map', 'Peta'), note: tr('all big folders', 'semua folder besar') },
  { id: 'largest' as Card, icon: Folder, title: tr('Largest', 'Terbesar'), note: folders.value[0] ? name(folders.value[0].path) : '', value: folders.value[0] ? gigabytes(folderBytes(folders.value[0])) : undefined },
  { id: 'tools' as Card, icon: Wrench, title: groups.tools.title(), note: tr('clean them in the tool itself', 'bersihkan dari alatnya'), value: gigabytes(total(tools.value)), isEnabled: tools.value.length > 0 },
])
const legend = computed(() => (Object.keys(groups) as DiskGroup[]).map((id) => ({ id, ...groups[id], bytes: shares.value?.[id] ?? 0 })).filter((group) => group.bytes > 0))

/** Path of the selected tile. Starts with the largest folder. */
const picked = ref<string | null>(null)
const selected = computed(() => folders.value.find((folder) => folder.path === picked.value) ?? folders.value[0] ?? null)
/** The first click selects, the second one opens. */
function pick(path: string) {
  if (selected.value?.path === path) show(path)
  else picked.value = path
}
const panel = computed(() => {
  const folder = selected.value
  if (!folder) return null
  const tint = groups[groupOf(folder)].tint
  const shown = folder.parts.filter((part) => part.bytes > 0).slice(0, 5)
  const rest = folderBytes(folder) - shown.reduce((sum, part) => sum + part.bytes, 0)
  const lines = [...shown.map((part, index) => ({ name: part.name, bytes: part.bytes, color: color(tint, 1 - index * 0.16) })), ...(rest > 0 ? [{ name: tr('Others', 'Lainnya'), bytes: rest, color: color(tint, 0.2) }] : [])]
  return {
    title: name(folder.path), headline: folder.isReadable ? gigabytes(folderBytes(folder)) : tr('Unknown', 'Tidak diketahui'),
    caption: `${Math.round(folderBytes(folder) / Math.max(total(folders.value), 1) * 100)}% ${tr('of what was measured', 'dari yang diukur')}`,
    bar: lines.map(({ bytes, color }) => ({ share: bytes, color })), lines: lines.map(({ bytes, ...line }) => ({ ...line, value: gigabytes(bytes) })), note: advice(folder),
  }
})

const partsSize = computed(() => (currentParts.value ? gigabytes(currentParts.value.reduce((sum, part) => sum + part.bytes, 0)) : '…'))
const isReadable = computed(() => (disk.trail.length === 1 ? current.value?.isReadable ?? false : disk.contents?.isReadable ?? !disk.isLoadingContents))
const statement = computed(() => (disk.trail.length === 1 && current.value ? advice(current.value) : disk.trail.length
  ? tr(`Part of ${name(disk.trail[0] ?? '')}.`, `Bagian dari ${name(disk.trail[0] ?? '')}.`)
  : ''))

function openPart(child: string) {
  open(join(currentPath.value, child))
}
</script>

<template>
  <div v-if="current">
    <button class="mb-5 flex items-center gap-1.5 text-[13px] font-medium text-accent hover:underline" @click="disk.trail.length === 1 ? close() : up()">
      <ChevronLeft :size="15" />{{ disk.trail.length === 1 ? tr('Disk map', 'Jelajah disk') : name(disk.trail.at(-2) ?? '') }}
    </button>
    <header class="mb-6">
      <div class="flex flex-wrap items-center gap-2.5">
        <span class="rounded-md px-2 py-0.5 text-[12px] font-semibold" :style="{ color: color(groups[groupOf(current)].tint), background: color(groups[groupOf(current)].tint, 0.12) }">{{ groups[groupOf(current)].title() }}</span>
        <h1 class="text-[26px] font-bold tracking-tight wide:text-[32px]">{{ name(currentPath) }}</h1>
      </div>
      <p class="mt-1.5 text-[15px] text-dim">{{ currentPath }}</p>
      <p class="mt-3 max-w-[620px] text-[14px] text-ink/85">{{ statement }}</p>
    </header>
    <dl class="mb-8 grid grid-cols-2 gap-3 min-[900px]:grid-cols-3">
      <div class="rounded-lg bg-rail p-3.5">
        <dt class="flex items-center gap-2 text-[12.5px] text-dim"><Ruler :size="13" />{{ tr('Size', 'Ukuran') }}</dt>
        <dd class="mt-1 text-[19px] font-semibold tabular-nums">{{ isReadable || disk.isLoadingContents ? partsSize : tr('Unknown', 'Tidak diketahui') }}</dd>
      </div>
      <div class="rounded-lg bg-rail p-3.5">
        <dt class="flex items-center gap-2 text-[12.5px] text-dim"><SquareStack :size="13" />{{ tr('Items inside', 'Isi folder') }}</dt>
        <dd class="mt-1 text-[19px] font-semibold tabular-nums">{{ currentParts ? currentParts.length : '…' }}</dd>
      </div>
    </dl>
    <DiskParts :parts="currentParts" :is-readable="isReadable" :is-loading="disk.trail.length > 1 && disk.isLoadingContents"
      :failed="disk.contentsFailed" @open="openPart" />
  </div>

  <template v-else>
    <ScreenHeader :title="title" :subtitle="subtitle"><ScanButton v-if="disk.folders" :is-busy="disk.isMeasuring" @scan="measure" /></ScreenHeader>

    <DriveStrip />

    <div v-if="disk.failed" class="rounded-lg bg-rail p-4">
      <p class="text-[14px] text-amber">{{ tr('The scan did not finish. Nothing was changed.', 'Pemindaian tidak selesai. Tidak ada yang diubah.') }}</p>
      <button class="mt-2.5 flex items-center gap-1.5 text-[13px] font-semibold text-accent hover:underline" @click="measure"><RotateCw :size="14" />{{ tr('Try again', 'Coba lagi') }}</button>
    </div>

    <div v-else-if="!disk.folders" class="max-w-[560px]">
      <p class="text-[15px] leading-relaxed text-dim">{{ isLinux ? tr('Prune measures everything in your home folder, and /usr, /var and /opt, where Linux and your apps are. It only reads sizes and names, and nothing changes. Links and other disks inside a folder are not counted.', 'Prune mengukur semua isi folder home kamu, lalu /usr, /var, dan /opt tempat Linux dan app-mu berada. Yang dibaca hanya ukuran dan nama, dan tidak ada yang berubah. Link dan disk lain di dalam folder tidak dihitung.') : tr('Prune measures your own folders, AppData, Program Files, ProgramData and Windows. It only reads sizes and names, and nothing changes. Links, junctions and files that live only in the cloud take no space here.', 'Prune mengukur folder milikmu, AppData, Program Files, ProgramData, dan Windows. Yang dibaca hanya ukuran dan nama, dan tidak ada yang berubah. Link, junction, dan file yang hanya ada di cloud tidak dihitung.') }}</p>
      <p v-if="disk.isMeasuring" class="mt-6 flex h-9 items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring folders…', 'Mengukur folder…') }}</p>
      <button v-else class="mt-6 flex h-9 items-center gap-2 rounded-lg bg-brand px-3.5 text-[13.5px] font-semibold text-white hover:bg-brand/85" @click="measure">
        <ScanSearch :size="15" />{{ tr('Measure the disk', 'Ukur disk') }}
      </button>
    </div>

    <template v-else>
      <ToolCards v-model="card" :cards="cards" class="mb-6" />
      <SplitView v-if="card === 'map' && folders.length">
        <DiskTiles :folders="folders" :selected="selected?.path ?? null" class="h-[420px] wide:h-[500px]" @pick="pick" />
        <div class="mt-4 flex flex-wrap gap-x-6 gap-y-2 text-[13.5px]">
          <p v-for="group in legend" :key="group.id" class="flex items-center gap-2"><i class="size-2.5 rounded-sm" :style="{ background: color(group.tint) }" /><span class="font-semibold">{{ group.title() }}</span><span class="text-dim tabular-nums">{{ gigabytes(group.bytes) }}</span></p>
        </div>
        <template #panel>
          <SidePanel v-if="panel && selected" v-bind="panel">
            <button type="button" class="mt-[18px] flex h-9 items-center gap-2 rounded-lg bg-brand px-3.5 text-[13.5px] font-semibold text-white hover:bg-brand/90" @click="show(selected.path)">{{ tr('See inside', 'Lihat isinya') }}<ArrowRight :size="15" /></button>
          </SidePanel>
        </template>
      </SplitView>
      <DiskRows v-else :key="card" :folders="card === 'tools' ? tools : folders" @open="show" />
      <p class="mt-5 text-[13px] text-dim">{{ isLinux ? tr('Folders that only an administrator may read are not counted.', 'Folder yang hanya boleh dibaca administrator tidak ikut dihitung.') : tr('System files and folders Windows protects are not counted. Neither are files that exist only in the cloud.', 'File sistem dan folder yang dilindungi Windows tidak ikut dihitung. File yang hanya ada di cloud juga tidak.') }}</p>
    </template>
  </template>
</template>
