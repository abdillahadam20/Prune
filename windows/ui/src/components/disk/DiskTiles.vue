<script setup lang="ts">
import { Folder } from 'lucide-vue-next'
import { computed, onBeforeUnmount, onMounted, ref } from 'vue'
import type { DiskFolder, DiskKind } from '../../api'
import { folderBytes, kinds, name } from '../../disk'
import { gigabytes, tr } from '../../language'
import { tiles } from './tiles'

const props = defineProps<{ folders: DiskFolder[] }>()
const emit = defineEmits<{ open: [path: string] }>()

/** As many as can be read and clicked at this size; the rest share the last tile. */
const most = 12
const gap = 3

const box = ref<HTMLElement | null>(null)
const width = ref(0)
const height = ref(300)
let observer: ResizeObserver | null = null

onMounted(() => {
  if (!box.value) return
  observer = new ResizeObserver(([entry]) => {
    if (!entry) return
    width.value = entry.contentRect.width
    height.value = entry.contentRect.height
  })
  observer.observe(box.value)
})
onBeforeUnmount(() => observer?.disconnect())

const pieces = computed(() => {
  const shown = props.folders.slice(0, most).map((folder) => ({
    path: folder.path, name: name(folder.path), bytes: folderBytes(folder), kind: folder.kind as DiskKind | null,
  }))
  const rest = props.folders.slice(most)
  if (!rest.length) return shown
  return [...shown, { path: '', name: tr('Others', 'Lainnya'), bytes: rest.reduce((sum, folder) => sum + folderBytes(folder), 0), kind: null }]
})

const laid = computed(() => {
  const spots = tiles(pieces.value.map((piece) => piece.bytes), width.value + gap, height.value + gap)
  return pieces.value.map((piece, index) => ({ piece, spot: spots[index], style: spotStyle(spots[index]) }))
})

function spotStyle(spot: { x: number; y: number; width: number; height: number } | undefined) {
  if (!spot) return { display: 'none' }
  return { left: `${spot.x}px`, top: `${spot.y}px`, width: `${Math.max(spot.width - gap, 2)}px`, height: `${Math.max(spot.height - gap, 2)}px` }
}

const tall = (spot: { height: number } | undefined) => (spot?.height ?? 0) > 46
</script>

<template>
  <div ref="box" class="relative h-[300px] w-full">
    <template v-for="entry in laid" :key="entry.piece.path || 'others'">
      <button v-if="entry.piece.path && entry.spot" class="absolute overflow-hidden rounded-md p-2 text-left hover:brightness-95"
        :class="entry.piece.kind ? kinds[entry.piece.kind].tint : 'bg-selected'" :style="entry.style"
        :title="`${entry.piece.path}, ${gigabytes(entry.piece.bytes)}`" @click="emit('open', entry.piece.path)">
        <span class="block truncate text-[13px] font-bold">{{ entry.piece.name }}</span>
        <span v-if="tall(entry.spot)" class="block truncate text-[12px] text-ink/75">{{ gigabytes(entry.piece.bytes) }}</span>
      </button>
      <div v-else-if="entry.spot" class="absolute overflow-hidden rounded-md bg-selected p-2" :style="entry.style">
        <span class="block truncate text-[13px] font-bold">{{ entry.piece.name }}</span>
        <span v-if="tall(entry.spot)" class="block truncate text-[12px] text-ink/75">{{ gigabytes(entry.piece.bytes) }}</span>
      </div>
    </template>
    <span v-if="!laid.some((entry) => entry.spot)" class="absolute inset-0 grid place-items-center text-faint">
      <Folder :size="28" :stroke-width="1.5" />
    </span>
  </div>
</template>
