<script setup lang="ts">
import { AppWindow, Clock, HardDrive } from 'lucide-vue-next'
import { computed, useTemplateRef, type Component } from 'vue'
import { color, type Tint } from '../../colors'
import { disk, groups, shares, type DiskGroup } from '../../disk'
import { gigabytes, tr } from '../../language'
import { useSize } from '../../size'
import { state } from '../../state'
import BlockLabel from '../BlockLabel.vue'
import { tiles } from '../disk/tiles'
import { isLinux } from '../../system'
import HomeCard from './HomeCard.vue'

const box = useTemplateRef<HTMLElement>('box')
const room = useSize(box)
const usage = computed(() => state.reading?.usage)
const used = computed(() => usage.value ? Math.max(usage.value.diskTotal - usage.value.diskFree, 0) : 0)

const others = computed(() => disk.drives.filter((drive) => !drive.isSystem).slice(0, 2))

/** Rough groups until the disk map was measured once, then what its folders really hold. */
const parts = computed(() => {
  const found = shares.value
  const known: { name: string; bytes: number; tint: Tint; icon: Component }[] = found
    ? (Object.keys(groups) as DiskGroup[]).map((group) => ({ name: groups[group].title(), bytes: found[group] ?? 0, tint: groups[group].tint, icon: groups[group].icon }))
    : [
        { name: tr('Apps', 'Aplikasi'), bytes: (state.installed ?? []).reduce((all, app) => all + app.appBytes, 0), tint: 'violet', icon: AppWindow },
        { name: tr('Temporary files', 'File sementara'), bytes: (state.cleanable?.caches ?? []).reduce((all, { bytes }) => all + bytes, 0), tint: 'amber', icon: Clock },
      ]
  const rest = Math.max(used.value - known.reduce((all, { bytes }) => all + bytes, 0), 0)
  const list = [...known, { name: known.some(({ bytes }) => bytes) ? tr('Everything else', 'Yang lainnya') : tr('Used', 'Terpakai'), bytes: rest, tint: 'faint' as Tint, icon: HardDrive }].filter(({ bytes }) => bytes > 0).sort((a, b) => b.bytes - a.bytes)
  const spots = tiles(list.map(({ bytes }) => bytes), room.width + 3, room.height + 3)
  return list.flatMap((part, index) => {
    const spot = spots[index]
    return spot ? [{ ...part, x: spot.x, y: spot.y, width: Math.max(spot.width - 3, 1), height: Math.max(spot.height - 3, 1) }] : []
  })
})
</script>

<template>
  <HomeCard section="disk" title="Disk" icon-class="" class="bg-rail">
    <span v-if="usage" class="mt-1 truncate text-[13px] text-dim">{{ tr(`${gigabytes(usage.diskFree)} free of ${gigabytes(usage.diskTotal)}`, `${gigabytes(usage.diskFree)} kosong dari ${gigabytes(usage.diskTotal)}`) }}</span>
    <span v-for="drive in others" :key="drive.path" class="truncate text-[13px] text-dim">{{ isLinux ? drive.label : drive.path.slice(0, 2) }} {{ tr(`${gigabytes(drive.free)} free of ${gigabytes(drive.total)}`, `${gigabytes(drive.free)} kosong dari ${gigabytes(drive.total)}`) }}</span>
    <span ref="box" class="relative mt-2.5 block min-h-0 flex-1">
      <span v-for="part in parts" :key="part.name" class="absolute rounded-lg" :style="{ left: `${part.x}px`, top: `${part.y}px`, width: `${part.width}px`, height: `${part.height}px`, background: color(part.tint, 0.45) }"><BlockLabel v-bind="part" /></span>
    </span>
  </HomeCard>
</template>
