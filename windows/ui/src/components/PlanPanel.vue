<script setup lang="ts">
import { GitBranch, LoaderCircle, MemoryStick, PackageX, Trash2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { isGivingFeedback } from '../feedback'
import { appMemory, counted, gigabytes, tr } from '../language'
import { isDisk, planItems, runConfirmed, state, total, type PlanItem } from '../state'
import { remark } from '../wording'
import PlanQuestion from './PlanQuestion.vue'

/** The items as they were when the question opened, so what runs is what was shown. */
const asked = ref<PlanItem[] | null>(null)

const disk = computed(() => planItems.value.filter(isDisk))
const uninstalls = computed(() => planItems.value.filter((item) => item.uninstall))
const apps = computed(() => planItems.value.filter((item) => item.app))
const openTasks = computed(() => disk.value.filter((item) => item.isOpenTask))
const cleanup = computed(() => disk.value.filter((item) => !item.isOpenTask))
const worktrees = computed(() => cleanup.value.filter((item) => item.work))
const caches = computed(() => disk.value.filter((item) => !item.work))
const freed = (belongs: (item: PlanItem, isInBin: boolean) => boolean) => state.results?.reduce((sum, { item, outcome, isInBin }) => sum + (outcome.kind === 'done' && belongs(item, isInBin) ? outcome.freed : 0), 0) ?? 0
/** The big number and the line under it. Disk comes first; memory is said apart, because the two do not add up. */
const headline = computed(() => {
  const isDone = state.results !== null
  const space = isDone ? freed((item, isInBin) => !item.app && !isInBin) : total(disk.value) + total(uninstalls.value)
  const memory = isDone ? freed((item) => !!item.app) : total(apps.value)
  const binned = isDone ? freed((_, isInBin) => isInBin) : 0
  if (binned && !space && !memory) return { size: gigabytes(binned), caption: tr('to the Recycle Bin', 'ke Recycle Bin') }
  const isChosen = isDone ? state.results!.some(({ outcome }) => outcome.kind === 'done') : planItems.value.length > 0
  if (!space && !memory && isChosen) return { size: tr('Size unknown', 'Ukuran tidak diketahui'), caption: isDone ? tr('uninstalled', 'sudah di-uninstall') : tr('Its installer did not write it down', 'Tidak dicatat oleh installer-nya') }
  if (!space && !memory) return { size: '0 GB', caption: isDone ? tr('nothing changed', 'tidak ada yang berubah') : tr('Nothing selected yet', 'Belum ada yang dipilih') }
  if (!space) return { size: appMemory(memory), caption: isDone ? tr('of memory freed', 'memori dibebaskan') : tr('of memory freed, at most', 'memori dibebaskan, paling banyak') }
  const more = memory ? tr(`, plus ${appMemory(memory)} of memory`, `, plus ${appMemory(memory)} memori`) : ''
  if (isDone) return { size: gigabytes(space), caption: tr('deleted', 'dihapus') + (binned ? tr(`, plus ${gigabytes(binned)} to the Recycle Bin`, `, plus ${gigabytes(binned)} ke Recycle Bin`) : '') + more }
  return { size: gigabytes(space), caption: tr('of disk freed', 'disk dibebaskan') + (more || tr(', at most', ', paling banyak')) }
})
const isBusy = computed(() => state.isRunningPlan || state.isScanning)
const isEnabled = computed(() => !isBusy.value && (state.results !== null || planItems.value.length > 0))
const label = computed(() => {
  if (state.isRunningPlan) return tr('Running…', 'Menjalankan…')
  if (state.isScanning) return tr('Checking your PC…', 'Memeriksa PC kamu…')
  if (state.results) return tr('Done', 'Selesai')
  if ([disk, apps, uninstalls].filter((group) => group.value.length).length > 1) return tr('Clean up now…', 'Bersihkan sekarang…')
  if (disk.value.length) return tr('Delete ', 'Hapus ') + gigabytes(total(disk.value)) + '…'
  if (uninstalls.value.length) return 'Uninstall ' + counted(uninstalls.value.length, 'app', 'app') + '…'
  return apps.value.length ? tr('Close ', 'Tutup ') + counted(apps.value.length, 'app', 'app') + '…' : tr('Nothing to run', 'Belum ada yang dijalankan')
})

function press() {
  if (state.results) state.results = null
  else asked.value = [...planItems.value]
}

function confirm(isPermanent: boolean) {
  const items = asked.value ?? []
  asked.value = null
  void runConfirmed(items, isPermanent)
}
</script>

<template>
  <aside class="flex w-[300px] shrink-0 flex-col border-l border-line bg-paper px-6 pt-14 pb-8 min-[1320px]:w-[360px] min-[1320px]:px-8">
    <p class="text-sm text-dim">{{ state.results ? tr('Result', 'Hasil') : tr('Plan', 'Rencana') }}</p>
    <p class="mt-1 leading-tight font-bold tracking-tight" :class="headline.size.length > 9 ? 'text-[26px]' : 'text-[44px]'">{{ headline.size }}</p>
    <p class="mt-1 text-sm text-dim">{{ headline.caption }}</p>
    <div class="mt-5 min-h-0 flex-1 overflow-y-auto text-[13.5px]">
      <ul v-if="state.results" class="space-y-3 border-t border-line pt-3">
        <li v-for="{ item, outcome } in state.results" :key="item.id">
          <div class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span v-if="outcome.kind === 'done' && outcome.freed" class="shrink-0 text-dim">{{ item.app ? appMemory(outcome.freed) : gigabytes(outcome.freed) }}</span></div>
          <p v-if="remark(outcome)" class="mt-0.5 text-[12.5px] text-amber">{{ remark(outcome) }}</p>
        </li>
      </ul>
      <template v-else>
      <div v-if="openTasks.length" class="mb-[22px] space-y-2.5 border-t border-line pt-3">
        <div class="flex items-center gap-2 text-[13px] font-semibold"><GitBranch :size="13" /><span class="flex-1">{{ tr('Work', 'Pekerjaan') }}</span>{{ gigabytes(total(openTasks)) }}</div>
        <div v-for="item in openTasks" :key="item.id" class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span class="shrink-0 text-dim">{{ gigabytes(item.bytes) }}</span></div>
        <p class="text-[12.5px] text-dim">{{ tr('You choose next: the Recycle Bin, or delete for good.', 'Nanti kamu pilih: ke Recycle Bin atau hapus permanen.') }}</p>
      </div>
      <div v-if="cleanup.length" class="mb-[22px] space-y-2.5 border-t border-line pt-3">
        <div class="flex items-center gap-2 text-[13px] font-semibold"><Trash2 :size="13" /><span class="flex-1">{{ tr('Clean', 'Bersihkan') }}</span>{{ gigabytes(total(cleanup)) }}</div>
        <div v-if="worktrees.length" class="flex justify-between gap-3"><span>{{ counted(worktrees.length, 'finished task', 'pekerjaan selesai') }}</span><span class="text-dim">{{ gigabytes(total(worktrees)) }}</span></div>
        <div v-for="item in caches" :key="item.id" class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span class="shrink-0 text-dim">{{ gigabytes(item.bytes) }}</span></div>
      </div>
      <div v-if="uninstalls.length" class="mb-[22px] space-y-2.5 border-t border-line pt-3">
        <div class="flex items-center gap-2 text-[13px] font-semibold"><PackageX :size="13" /><span class="flex-1">Uninstall</span>{{ total(uninstalls) ? gigabytes(total(uninstalls)) : '?' }}</div>
        <div v-for="item in uninstalls" :key="item.id" class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span class="shrink-0 text-dim">{{ item.bytes ? gigabytes(item.bytes) : '?' }}</span></div>
      </div>
      <div v-if="apps.length" class="space-y-2.5 border-t border-line pt-3">
        <div class="flex items-center gap-2 text-[13px] font-semibold"><MemoryStick :size="13" /><span class="flex-1">{{ tr('Optimize', 'Optimalkan') }}</span>{{ appMemory(total(apps)) }}</div>
        <div v-for="item in apps" :key="item.id" class="flex justify-between gap-3"><span class="truncate">{{ tr('Close ', 'Tutup ') + item.name }}</span><span class="shrink-0 text-dim">{{ appMemory(item.bytes) }}</span></div>
      </div>
      </template>
    </div>
    <p v-if="state.planFailed" class="mt-3 text-[12.5px] text-amber">{{ tr('The plan stopped with an error. Scan again to see what is left.', 'Rencana berhenti karena galat. Pindai ulang untuk melihat sisanya.') }}</p>
    <button :disabled="!isEnabled" class="mt-4 flex h-[50px] items-center justify-center gap-2.5 rounded-[10px] text-[15px] font-semibold"
      :class="isEnabled ? 'bg-brand text-white' : 'cursor-default bg-selected text-dim'" @click="press">
      <LoaderCircle v-if="isBusy" :size="16" class="animate-spin" />{{ label }}
    </button>
    <p v-if="state.isRunningPlan && uninstalls.length" class="mt-3.5 text-[12.5px] text-dim">{{ tr('An uninstaller opens in its own window. Answer its questions there.', 'Uninstaller terbuka di jendelanya sendiri. Jawab pertanyaannya di sana.') }}</p>
    <p v-if="state.results" class="mt-3.5 text-center text-[13px] text-dim">{{ tr('Something missing?', 'Ada yang kurang?') }} <button type="button" class="font-semibold text-brand" @click="isGivingFeedback = true">{{ tr('Send feedback', 'Kirim masukan') }}</button></p>
    <p v-else class="mt-3.5 text-center text-xs text-dim">{{ tr('Nothing changes until you confirm.', 'Kamu konfirmasi dulu sebelum ada yang berubah.') }}</p>
    <PlanQuestion v-if="asked" :items="asked" @cancel="asked = null" @confirm="confirm" />
  </aside>
</template>
