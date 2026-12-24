<script setup lang="ts">
import { Ellipsis } from 'lucide-vue-next'
import { computed } from 'vue'
import type { DiskFolder } from '../../api'
import { color } from '../../colors'
import { folderBytes, groupOf, groups, name } from '../../disk'
import { gigabytes } from '../../language'
import BlockLabel from '../BlockLabel.vue'
import { arrange } from './tiles'

/** A folder block: its name and size at the top, its parts as a smaller map inside. */
const props = defineProps<{ folder: DiskFolder; width: number; height: number; isSelected: boolean }>()

const GAP = 3
const HEAD = 36
const EDGE = 8
const group = computed(() => groups[groupOf(props.folder)])
const isSmall = computed(() => props.width < 90 || props.height < 70)
/** The parts by their real bytes. Those too small to read share the last block. */
const parts = computed(() => {
  if (isSmall.value) return []
  const found = props.folder.parts.filter((part) => part.bytes > 0)
  const { count, rest, spots } = arrange(found.map((part) => part.bytes), props.width - EDGE * 2 + GAP, props.height - HEAD - EDGE + GAP, { most: 12, width: 40, height: 26, slack: 0.015 })
  const shown = [...found.slice(0, count).map((part, index) => ({ name: part.name, bytes: part.bytes, icon: group.value.icon, strength: index ? 0.35 : 0.55 })),
    ...(rest ? [{ name: `+${found.length - count}`, bytes: rest, icon: Ellipsis, strength: 0.22 }] : [])]
  return shown.flatMap((part, index) => {
    const spot = spots[index]
    return spot ? [{ ...part, x: spot.x + EDGE, y: spot.y + HEAD, width: Math.max(spot.width - GAP, 1), height: Math.max(spot.height - GAP, 1) }] : []
  })
})
</script>

<template>
  <span class="absolute inset-0 block overflow-hidden rounded-[11px]" :style="{ background: color(group.tint, 0.18), boxShadow: isSelected ? `inset 0 0 0 2.5px ${color(group.tint)}` : undefined }">
    <BlockLabel v-if="isSmall" :name="name(folder.path)" :bytes="folderBytes(folder)" :icon="group.icon" :width="width" :height="height" />
    <template v-else>
      <span class="flex h-9 items-center justify-between gap-2 px-3 text-sm font-semibold"><span class="truncate">{{ name(folder.path) }}</span><span v-if="width >= 150" class="shrink-0 text-[12.5px] font-normal text-dim">{{ gigabytes(folderBytes(folder)) }}</span></span>
      <span v-for="part in parts" :key="part.name" class="absolute rounded-md" :style="{ left: `${part.x}px`, top: `${part.y}px`, width: `${part.width}px`, height: `${part.height}px`, background: color(group.tint, part.strength) }"><BlockLabel :name="part.name" :bytes="part.bytes" :icon="part.icon" :width="part.width" :height="part.height" /></span>
    </template>
  </span>
</template>
