<script setup lang="ts">
import { Cpu, HardDrive, Laptop, MemoryStick, Monitor } from 'lucide-vue-next'
import { computed, type Component } from 'vue'
import type { DiskState } from '../../api'
import { disk } from '../../disk'
import { counted, gigabytes, memory, tr } from '../../language'
import { state } from '../../state'
import { isLinux } from '../../system'

/** What this PC is, in one row. What Windows does not tell is left out. */
const healthWords: Record<NonNullable<DiskState['health']>, () => string> = {
  good: () => tr('healthy', 'sehat'), warning: () => tr('needs attention', 'perlu diperhatikan'), bad: () => tr('failing, back up your files', 'mulai rusak, cadangkan filemu'),
}
const facts = computed(() => {
  const { device, reading, diskStates } = state
  if (!device) return []
  const list: { icon: Component; name: string; value: string; note: string; tint?: string }[] = []
  if (device.model) list.push({ icon: Laptop, name: tr('Model', 'Model'), value: device.model, note: device.graphics.join(', ') })
  if (device.processor) list.push({ icon: Cpu, name: tr('Processor', 'Prosesor'), value: device.processor, note: device.threads ? counted(device.threads, 'thread', 'thread') : '' })
  if (reading) list.push({ icon: MemoryStick, name: tr('Memory', 'Memori'), value: `${memory(reading.usage.memoryTotal, 0)} GB`, note: '' })
  if (device.system) list.push({ icon: Monitor, name: tr('System', 'Sistem'), value: device.system, note: '' })
  for (const drive of disk.drives) {
    const known = diskStates.find(({ path }) => path === drive.path)
    list.push({
      icon: HardDrive, name: `${known?.kind ?? 'Disk'} ${isLinux ? drive.label : drive.path.slice(0, 2)}`.trim(), value: gigabytes(drive.total),
      note: [known?.health && healthWords[known.health](), known?.celsius != null && `${known.celsius} °C`].filter(Boolean).join(', '),
      tint: known?.health === 'bad' ? 'text-red' : known?.health === 'warning' ? 'text-amber' : undefined,
    })
  }
  return list
})
</script>

<template>
  <section v-if="facts.length" class="rounded-2xl bg-rail p-[22px]">
    <h2 class="text-[19px] leading-6 font-bold">{{ tr('This PC', 'PC ini') }}</h2>
    <dl class="mt-4 grid grid-cols-3 gap-x-6 gap-y-5">
      <div v-for="fact in facts" :key="fact.name" class="min-w-0">
        <dt class="flex items-center gap-1.5 text-[12.5px] text-dim"><component :is="fact.icon" :size="14" class="shrink-0" />{{ fact.name }}</dt>
        <dd class="mt-1 text-[15px] leading-5 font-semibold break-words">{{ fact.value }}<span v-if="fact.note" class="block text-[12.5px] font-normal" :class="fact.tint ?? 'text-dim'">{{ fact.note }}</span></dd>
      </div>
    </dl>
  </section>
</template>
