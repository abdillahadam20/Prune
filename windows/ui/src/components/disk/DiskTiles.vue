<script setup lang="ts">
import { computed, useTemplateRef } from 'vue'
import type { DiskFolder } from '../../api'
import { color } from '../../colors'
import { folderBytes, groupOf, groups, name } from '../../disk'
import { gigabytes, tr } from '../../language'
import { useSize } from '../../size'
import BlockLabel from '../BlockLabel.vue'
import FolderTile from './FolderTile.vue'
import { arrange } from './tiles'

/** The map itself. Small folders share one last tile, so every tile can be read and clicked. */
const props = defineProps<{ folders: DiskFolder[]; selected: string | null }>()
defineEmits<{ pick: [path: string] }>()

const box = useTemplateRef<HTMLElement>('box')
const room = useSize(box)
const GAP = 3

const map = computed(() => {
  const folders = props.folders.filter((folder) => folderBytes(folder) > 0)
  const { count, rest, spots } = arrange(folders.map(folderBytes), room.width + GAP, room.height + GAP, { most: 14, width: 62, height: 32 })
  const place = (index: number) => {
    const spot = spots[index]
    return spot && { x: spot.x, y: spot.y, width: Math.max(spot.width - GAP, 1), height: Math.max(spot.height - GAP, 1) }
  }
  const last = rest ? place(count) : undefined
  // The names of the small ones, as many as fit.
  const lines = last ? Math.max(Math.floor((last.height - 44) / 22), 1) : 0
  const small = folders.slice(count)
  const shown = small.length > lines ? Math.max(lines - 1, 1) : small.length
  return {
    tiles: folders.slice(0, count).flatMap((folder, index) => { const spot = place(index); return spot ? [{ folder, spot }] : [] }),
    others: last && { spot: last, bytes: rest, folders: small.slice(0, shown), more: small.length - shown, isSmall: last.width < 120 || last.height < 90 },
  }
})
const at = (spot: { x: number; y: number; width: number; height: number }) => ({ left: `${spot.x}px`, top: `${spot.y}px`, width: `${spot.width}px`, height: `${spot.height}px` })
</script>

<template>
  <div ref="box" class="relative">
    <template v-if="room.width">
      <button v-for="{ folder, spot } in map.tiles" :key="folder.path" type="button" class="absolute rounded-[11px] text-left" :style="at(spot)" :aria-pressed="selected === folder.path"
        :aria-label="`${name(folder.path)}, ${gigabytes(folderBytes(folder))}`" :title="`${folder.path}, ${gigabytes(folderBytes(folder))}`" @click="$emit('pick', folder.path)">
        <FolderTile :folder="folder" :width="spot.width" :height="spot.height" :is-selected="selected === folder.path" />
      </button>
      <div v-if="map.others" class="absolute overflow-hidden rounded-[11px] bg-selected text-xs" :style="at(map.others.spot)">
        <BlockLabel v-if="map.others.isSmall" :name="tr('Others', 'Lainnya')" :bytes="map.others.bytes" :icon="groups.files.icon" :width="map.others.spot.width" :height="map.others.spot.height" />
        <template v-else>
          <p class="flex h-9 items-center justify-between gap-2 px-3 text-sm font-semibold">{{ tr('Others', 'Lainnya') }}<span class="text-[12.5px] font-normal text-dim">{{ gigabytes(map.others.bytes) }}</span></p>
          <p v-for="folder in map.others.folders" :key="folder.path" class="flex h-[22px] items-center gap-[7px] pr-2 pl-3"><i class="size-2 shrink-0 rounded-sm" :style="{ background: color(groups[groupOf(folder)].tint) }" /><span class="min-w-0 flex-1 truncate">{{ name(folder.path) }}</span><span v-if="map.others.spot.width >= 170" class="text-dim">{{ gigabytes(folderBytes(folder)) }}</span></p>
          <p v-if="map.others.more" class="flex h-[22px] items-center pl-3 text-dim">+{{ map.others.more }} {{ tr('more', 'lainnya') }}</p>
        </template>
      </div>
    </template>
  </div>
</template>
