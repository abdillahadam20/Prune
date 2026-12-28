<script setup lang="ts">
import { ChevronRight, X } from 'lucide-vue-next'
import { computed } from 'vue'
import { appMemory, counted, gigabytes, memory, tr } from '../language'
import { isDisk, openFinishedTasks, openItem, planItems, state, total, type PlanItem, type Section } from '../state'
import { remark, sections } from '../wording'

/** What the plan holds, or what happened after it ran. Opens above the plan bar. */
const emit = defineEmits<{ close: [] }>()

const row = (item: PlanItem) => ({ name: item.app ? tr('Close ', 'Tutup ') + item.name : item.name, size: item.app ? appMemory(item.bytes) : item.bytes || !item.uninstall ? gigabytes(item.bytes) : '?', open: () => openItem(item) })
/** What Windows itself says, next to what each item gave back. */
const measured = computed(() => {
  if (!state.results || !state.measured) return null
  const { before, after } = state.measured
  const closed = state.results.some(({ item, outcome }) => item.app && outcome.kind === 'done')
  const deleted = state.results.some(({ item, outcome, isInBin }) => !item.app && !isInBin && outcome.kind === 'done')
  const lines = [
    ...(closed ? [{ name: tr('Memory used', 'Memori terpakai'), value: `${memory(before.memoryUsed)} → ${memory(after.memoryUsed)} GB` }] : []),
    ...(closed && before.swapUsed ? [{ name: tr('Page file', 'Page file'), value: `${memory(before.swapUsed)} → ${memory(after.swapUsed)} GB` }] : []),
    ...(deleted ? [{ name: tr('Free disk space', 'Disk kosong'), value: `${gigabytes(before.diskFree)} → ${gigabytes(after.diskFree)}` }] : []),
  ]
  const freed = state.results.reduce((sum, { item, outcome }) => sum + (item.app && outcome.kind === 'done' ? outcome.freed : 0), 0)
  const isRefilled = closed && before.memoryUsed - after.memoryUsed < freed / 2
  return lines.length ? { lines, note: isRefilled ? tr('Memory did not drop as much as the apps used. Other apps took it, or Windows used it for what was in the page file.', 'Memori tidak turun sebanyak yang tadi dipakai app-nya. Bagian itu dipakai app lain, atau diisi Windows dengan isi page file.') : '' } : null
})
const groups = computed(() => {
  const open = planItems.value.filter((item) => item.isOpenTask)
  const cleanup = planItems.value.filter((item) => isDisk(item) && !item.isOpenTask)
  const tasks = cleanup.filter((item) => item.work)
  const uninstalls = planItems.value.filter((item) => item.uninstall)
  const apps = planItems.value.filter((item) => item.app)
  return [
    { section: 'work' as Section, count: open.length, size: gigabytes(total(open)), rows: open.map(row), note: tr('You choose next: the Recycle Bin, or delete for good.', 'Nanti kamu pilih: ke Recycle Bin atau hapus permanen.') },
    { section: 'clean' as Section, count: cleanup.length, size: gigabytes(total(cleanup)), note: '',
      rows: [...(tasks.length ? [{ name: counted(tasks.length, 'finished task', 'pekerjaan selesai'), size: gigabytes(total(tasks)), open: openFinishedTasks }] : []), ...cleanup.filter((item) => !item.work).map(row)] },
    { section: 'uninstall' as Section, count: uninstalls.length, size: total(uninstalls) ? gigabytes(total(uninstalls)) : '?', rows: uninstalls.map(row), note: '' },
    { section: 'optimize' as Section, count: apps.length, size: appMemory(total(apps)), rows: apps.map(row), note: '' },
  ].filter((group) => group.count)
})
</script>

<template>
  <section class="w-[380px] rounded-xl border border-line bg-solid text-[13.5px] shadow-2xl">
    <h2 class="flex items-center justify-between py-3 pr-3.5 pl-5 text-[15px] font-semibold">{{ state.results ? tr('Result', 'Hasil') : tr('In the plan', 'Isi rencana') }}
      <button type="button" :title="tr('Close', 'Tutup')" :aria-label="tr('Close', 'Tutup')" class="grid size-7 place-items-center rounded-full bg-selected text-dim" @click="$emit('close')"><X :size="14" :stroke-width="2.5" /></button></h2>
    <div class="max-h-[400px] overflow-y-auto px-5 pb-5">
      <dl v-if="measured" class="space-y-2 border-t border-line py-3">
        <div v-for="line in measured.lines" :key="line.name" class="flex justify-between gap-3"><dt class="font-medium">{{ line.name }}</dt><dd class="shrink-0 font-semibold tabular-nums">{{ line.value }}</dd></div>
        <p v-if="measured.note" class="text-[12.5px] text-dim">{{ measured.note }}</p>
      </dl>
      <ul v-if="state.results" class="space-y-3 border-t border-line pt-3">
        <li v-for="{ item, outcome } in state.results" :key="item.id">
          <div class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span v-if="outcome.kind === 'done' && outcome.freed" class="shrink-0 text-dim">{{ item.app ? appMemory(outcome.freed) : gigabytes(outcome.freed) }}</span></div>
          <p v-if="remark(outcome)" class="mt-0.5 text-[12.5px] text-amber">{{ remark(outcome) }}</p>
        </li>
      </ul>
      <div v-else class="space-y-[22px]">
        <div v-for="group in groups" :key="group.section" class="space-y-2.5 border-t border-line pt-3">
          <h3 class="flex items-center gap-2 text-[13px] font-semibold"><component :is="sections[group.section].icon" :size="14" /><span class="flex-1">{{ sections[group.section].title() }}</span>{{ group.size }}</h3>
          <button v-for="(line, index) in group.rows" :key="index" type="button" :title="tr('Show where it is', 'Tampilkan tempatnya')" class="flex w-full items-center gap-2 text-left hover:underline" @click="emit('close'); line.open()"><span class="flex-1 truncate">{{ line.name }}</span><span class="shrink-0 text-dim">{{ line.size }}</span><ChevronRight :size="13" class="shrink-0 text-dim" /></button>
          <p v-if="group.note" class="text-[12.5px] text-dim">{{ group.note }}</p>
        </div>
      </div>
    </div>
  </section>
</template>
