<script setup lang="ts">
import { ChevronLeft, LoaderCircle, RotateCw, Ruler, ScanSearch, SquareStack } from 'lucide-vue-next'
import { computed } from 'vue'
import DiskParts from '../components/disk/DiskParts.vue'
import DiskRows from '../components/disk/DiskRows.vue'
import DiskTiles from '../components/disk/DiskTiles.vue'
import { close, current, currentParts, currentPath, disk, join, kinds, legend, measure, name, open, show, total, up } from '../disk'
import { gigabytes, tr } from '../language'

const folders = computed(() => disk.folders ?? [])
const size = computed(() => gigabytes(total(folders.value)))

const title = computed(() => (disk.folders ? tr(`${size.value} in the folders that fill the disk`, `${size.value} di folder yang memenuhi disk`) : tr('Disk map', 'Jelajah disk')))
const subtitle = computed(() => (disk.folders
  ? tr('Amber can be cleaned from its tool. Blue is only shown.', 'Yang kuning bisa dibersihkan dari alatnya. Yang biru hanya ditampilkan.')
  : tr('Windows shows no size for these folders, but they can hold a lot.', 'Windows tidak menunjukkan ukuran folder ini, padahal isinya bisa besar.')))

const partsSize = computed(() => (currentParts.value ? gigabytes(currentParts.value.reduce((sum, part) => sum + part.bytes, 0)) : '…'))
const isReadable = computed(() => (disk.trail.length === 1 ? current.value?.isReadable ?? false : disk.contents?.isReadable ?? !disk.isLoadingContents))
const statement = computed(() => (disk.trail.length === 1 && current.value ? kinds[current.value.kind].advice() : disk.trail.length
  ? tr(`Part of ${name(disk.trail[0] ?? '')}.`, `Bagian dari ${name(disk.trail[0] ?? '')}.`)
  : ''))

function openPart(child: string) {
  open(join(currentPath.value, child))
}
</script>

<template>
  <div v-if="current">
    <button class="mb-5 flex items-center gap-1.5 text-[13px] font-medium text-brand hover:underline" @click="disk.trail.length === 1 ? close() : up()">
      <ChevronLeft :size="15" />{{ disk.trail.length === 1 ? tr('Disk map', 'Jelajah disk') : name(disk.trail.at(-2) ?? '') }}
    </button>
    <header class="mb-6">
      <div class="flex flex-wrap items-center gap-2.5">
        <span class="rounded-md px-2 py-0.5 text-[12px] font-semibold" :class="kinds[current.kind].tint">{{ kinds[current.kind].title() }}</span>
        <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ name(currentPath) }}</h1>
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
    <header class="mb-8">
      <div class="flex items-center justify-between gap-4">
        <h1 class="text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]">{{ title }}</h1>
        <button v-if="disk.folders" :disabled="disk.isMeasuring"
          class="flex h-8 shrink-0 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="measure">
          <component :is="disk.isMeasuring ? LoaderCircle : RotateCw" :size="14" :class="{ 'animate-spin': disk.isMeasuring }" />{{ tr('Scan again', 'Pindai ulang') }}
        </button>
      </div>
      <p class="mt-1.5 text-[15px] text-dim">{{ subtitle }}</p>
    </header>

    <div v-if="disk.failed" class="rounded-lg bg-rail p-4">
      <p class="text-[14px] text-amber">{{ tr('The scan did not finish. Nothing was changed.', 'Pemindaian tidak selesai. Tidak ada yang diubah.') }}</p>
      <button class="mt-2.5 flex items-center gap-1.5 text-[13px] font-semibold text-brand hover:underline" @click="measure"><RotateCw :size="14" />{{ tr('Try again', 'Coba lagi') }}</button>
    </div>

    <div v-else-if="!disk.folders" class="max-w-[560px]">
      <p class="text-[15px] leading-relaxed text-dim">{{ tr('Prune measures your own folders, AppData, Program Files, ProgramData and Windows. It only reads sizes and names, and nothing changes. Links, junctions and files that live only in the cloud take no space here.', 'Prune mengukur folder milikmu, AppData, Program Files, ProgramData, dan Windows. Yang dibaca hanya ukuran dan nama, dan tidak ada yang berubah. Link, junction, dan file yang hanya ada di cloud tidak dihitung.') }}</p>
      <p v-if="disk.isMeasuring" class="mt-6 flex h-9 items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring folders…', 'Mengukur folder…') }}</p>
      <button v-else class="mt-6 flex h-9 items-center gap-2 rounded-lg bg-brand px-3.5 text-[13.5px] font-semibold text-white hover:bg-brand/85" @click="measure">
        <ScanSearch :size="15" />{{ tr('Measure the disk', 'Ukur disk') }}
      </button>
    </div>

    <template v-else>
      <DiskTiles v-if="folders.length" :folders="folders" @open="show" />
      <div class="mt-5 flex flex-wrap gap-x-10 gap-y-3">
        <div v-for="group in legend" :key="group.kind" class="flex items-center gap-2.5">
          <i class="size-2.5 rounded-sm" :class="group.dot" />
          <span class="text-[13px] text-ink">{{ group.title() }}</span>
          <span class="text-[13px] tabular-nums text-dim">{{ gigabytes(group.bytes) }}</span>
        </div>
      </div>
      <div class="mt-8">
        <DiskRows :folders="folders" @open="show" />
      </div>
      <p class="mt-5 text-[13px] text-dim">{{ tr('System files, other drives and folders Windows protects are not counted. So are files that exist only in the cloud.', 'File sistem, drive lain, dan folder yang dilindungi Windows tidak ikut dihitung. File yang hanya ada di cloud juga tidak.') }}</p>
    </template>
  </template>
</template>
