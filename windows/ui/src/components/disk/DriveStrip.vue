<script setup lang="ts">
import { HardDrive } from 'lucide-vue-next'
import type { Drive } from '../../api'
import { disk, pickDrive } from '../../disk'
import { gigabytes, tr } from '../../language'
import { isLinux } from '../../system'

/** Every disk of this PC with its free space. The map below shows the picked one. */
const letter = (path: string) => path.replace(/\\$/, '')
/** On Linux the path of another disk already ends in its name. */
const label = (drive: Drive) => drive.isSystem ? drive.label || tr('Windows', 'Windows') : isLinux ? '' : drive.label
</script>

<template>
  <div v-if="disk.drives.length" class="mb-6 grid grid-cols-[repeat(auto-fit,minmax(230px,1fr))] gap-3" role="group" :aria-label="tr('Disks', 'Disk')">
    <button v-for="drive in disk.drives" :key="drive.path" type="button" :aria-pressed="disk.drive === (drive.isSystem ? '' : drive.path)"
      class="min-w-0 rounded-xl border p-4 text-left" :class="disk.drive === (drive.isSystem ? '' : drive.path) ? 'border-brand bg-accent/8' : 'border-line hover:bg-rail'" @click="pickDrive(drive)">
      <span class="flex items-center gap-2 text-[15px] font-semibold"><HardDrive :size="15" class="shrink-0" /><span :class="{ truncate: isLinux }">{{ letter(drive.path) }}</span><span class="truncate font-normal text-dim">{{ label(drive) }}</span></span>
      <span class="mt-2.5 block h-1.5 overflow-hidden rounded-full bg-track"><i class="block h-full rounded-full" :class="drive.free / drive.total < 0.1 ? 'bg-red' : 'bg-ink'" :style="{ width: `${(1 - drive.free / drive.total) * 100}%` }" /></span>
      <span class="mt-2 block text-[13px] text-dim tabular-nums">{{ tr(`${gigabytes(drive.free)} free of ${gigabytes(drive.total)}`, `${gigabytes(drive.free)} kosong dari ${gigabytes(drive.total)}`) }}</span>
    </button>
  </div>
</template>
