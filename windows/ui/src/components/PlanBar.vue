<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed, ref, watch } from 'vue'
import { isGivingFeedback } from '../feedback'
import { appMemory, counted, gigabytes, tr } from '../language'
import { dismissResults, isDisk, planItems, runConfirmed, state, total, type PlanItem } from '../state'
import { remark } from '../wording'
import PlanDetails from './PlanDetails.vue'
import PlanQuestion from './PlanQuestion.vue'

/** The items as they were when the question opened, so what runs is what was shown. */
const asked = ref<PlanItem[] | null>(null)
/** The result opens by itself, because it says what did not work. */
const showsDetails = ref(state.results !== null)
watch(() => state.results !== null, (hasResults) => { showsDetails.value = hasResults })

const disk = computed(() => planItems.value.filter(isDisk))
const uninstalls = computed(() => planItems.value.filter((item) => item.uninstall))
const apps = computed(() => planItems.value.filter((item) => item.app))
const freed = (belongs: (item: PlanItem, isInBin: boolean) => boolean) => state.results?.reduce((sum, { item, outcome, isInBin }) => sum + (outcome.kind === 'done' && belongs(item, isInBin) ? outcome.freed : 0), 0) ?? 0
const unclear = computed(() => state.results?.filter(({ outcome }) => remark(outcome)).length ?? 0)
/** The big number and the line beside it. Disk comes first; memory is said apart, because the two do not add up. */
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
  if (state.results) return tr('Close result', 'Tutup hasil')
  if ([disk, apps, uninstalls].filter((group) => group.value.length).length > 1) return tr('Clean up now…', 'Bersihkan sekarang…')
  if (disk.value.length) return (disk.value.some((item) => item.isOpenTask || item.thing) ? tr('Delete ', 'Hapus ') : tr('Clean ', 'Bersihkan ')) + gigabytes(total(disk.value)) + '…'
  if (uninstalls.value.length) return 'Uninstall ' + counted(uninstalls.value.length, 'app', 'app') + '…'
  return apps.value.length ? tr('Close ', 'Tutup ') + counted(apps.value.length, 'app', 'app') + '…' : tr('Nothing to run', 'Belum ada yang dijalankan')
})

function press() {
  showsDetails.value = false
  if (state.results) dismissResults()
  else asked.value = [...planItems.value]
}

function confirm(isPermanent: boolean) {
  const items = asked.value ?? []
  asked.value = null
  void runConfirmed(items, isPermanent)
}
</script>

<template>
  <footer class="relative z-20 flex h-[92px] shrink-0 items-center gap-3.5 border-t border-line bg-paper px-8 wide:px-12">
    <p class="shrink-0 font-bold tracking-tight" :class="headline.size.length > 9 ? 'text-2xl' : 'text-4xl'">{{ headline.size }}</p>
    <div class="min-w-0">
      <p class="text-[15px] font-semibold">{{ state.results ? tr('Result', 'Hasil') : tr('Plan', 'Rencana') }}</p>
      <p v-if="state.planFailed" role="alert" class="truncate text-[13px] text-amber">{{ tr('The plan stopped with an error. Scan again to see what is left.', 'Rencana berhenti karena galat. Pindai ulang untuk melihat sisanya.') }}</p>
      <p v-else class="truncate text-[13px] text-dim">{{ headline.caption }}<span v-if="unclear" class="ml-2 text-amber">{{ tr(unclear === 1 ? '1 item needs a look' : `${unclear} items need a look`, `${unclear} perlu dilihat`) }}</span></p>
    </div>
    <div class="relative shrink-0" @keydown.escape="showsDetails = false">
      <button type="button" :disabled="!state.results && !planItems.length" :aria-expanded="showsDetails" class="h-8 rounded-lg border border-line bg-surface px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" @click="showsDetails = !showsDetails">{{ tr('Details', 'Rincian') }}</button>
      <template v-if="showsDetails && (state.results || planItems.length)">
        <div class="fixed inset-0" @click="showsDetails = false" />
        <PlanDetails class="absolute bottom-full left-1/2 mb-3 -translate-x-1/2" @close="showsDetails = false" />
      </template>
    </div>
    <p class="ml-auto hidden truncate text-[13px] text-dim wide:block">
      <template v-if="state.results">{{ tr('Something missing?', 'Ada yang kurang?') }} <button type="button" class="font-semibold text-accent" @click="isGivingFeedback = true">{{ tr('Send feedback', 'Kirim masukan') }}</button></template>
      <template v-else-if="state.isRunningPlan && uninstalls.length">{{ tr('An uninstaller opens in its own window. Answer its questions there.', 'Uninstaller terbuka di jendelanya sendiri. Jawab pertanyaannya di sana.') }}</template>
      <template v-else>{{ tr('Nothing changes until you confirm.', 'Kamu konfirmasi dulu sebelum ada yang berubah.') }}</template>
    </p>
    <button type="button" :disabled="!isEnabled" class="ml-auto flex h-[46px] shrink-0 items-center gap-2.5 rounded-[11px] px-[26px] text-[15px] font-semibold wide:ml-0"
      :class="isEnabled ? 'bg-brand text-white' : 'cursor-default bg-selected text-dim'" @click="press">
      <LoaderCircle v-if="isBusy" :size="16" class="animate-spin" />{{ label }}
    </button>
    <PlanQuestion v-if="asked" :items="asked" @cancel="asked = null" @confirm="confirm" />
  </footer>
</template>
