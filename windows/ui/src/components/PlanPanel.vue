<script setup lang="ts">
import { LoaderCircle, Trash2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { counted, gigabytes, tr } from '../language'
import { planItems, runConfirmed, state, total, type PlanItem } from '../state'
import { remark } from '../wording'
import PlanQuestion from './PlanQuestion.vue'

/** The items as they were when the question opened, so what runs is what was shown. */
const asked = ref<PlanItem[] | null>(null)

const worktrees = computed(() => planItems.value.filter((item) => item.work))
const caches = computed(() => planItems.value.filter((item) => !item.work))
const freed = computed(() => state.results?.reduce((sum, { outcome }) => sum + (outcome.kind === 'done' ? outcome.freed : 0), 0) ?? 0)
const isBusy = computed(() => state.isRunningPlan || state.isScanning)
const isEnabled = computed(() => !isBusy.value && (state.results !== null || planItems.value.length > 0))
const label = computed(() => {
  if (state.isRunningPlan) return tr('Running…', 'Menjalankan…')
  if (state.isScanning) return tr('Checking your PC…', 'Memeriksa PC kamu…')
  if (state.results) return tr('Done', 'Selesai')
  return planItems.value.length ? tr('Delete ', 'Hapus ') + gigabytes(total(planItems.value)) + '…' : tr('Nothing to run', 'Belum ada yang dijalankan')
})

function press() {
  if (state.results) state.results = null
  else asked.value = [...planItems.value]
}

function confirm() {
  const items = asked.value ?? []
  asked.value = null
  void runConfirmed(items)
}
</script>

<template>
  <aside class="flex w-[300px] shrink-0 flex-col border-l border-line bg-paper px-6 pt-14 pb-8 min-[1320px]:w-[360px] min-[1320px]:px-8">
    <p class="text-sm text-dim">{{ state.results ? tr('Result', 'Hasil') : tr('Plan', 'Rencana') }}</p>
    <p class="mt-1 text-[44px] leading-tight font-bold tracking-tight">{{ gigabytes(state.results ? freed : total(planItems)) }}</p>
    <p class="mt-1 text-sm text-dim">
      <template v-if="state.results">{{ freed ? tr('deleted', 'dihapus') : tr('nothing changed', 'tidak ada yang berubah') }}</template>
      <template v-else>{{ planItems.length ? tr('of disk freed, at most', 'disk dibebaskan, paling banyak') : tr('Nothing selected yet', 'Belum ada yang dipilih') }}</template>
    </p>
    <div class="mt-5 min-h-0 flex-1 overflow-y-auto text-[13.5px]">
      <ul v-if="state.results" class="space-y-3 border-t border-line pt-3">
        <li v-for="{ item, outcome } in state.results" :key="item.id">
          <div class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span v-if="outcome.kind === 'done' && outcome.freed" class="shrink-0 text-dim">{{ gigabytes(outcome.freed) }}</span></div>
          <p v-if="remark(outcome)" class="mt-0.5 text-[12.5px] text-amber">{{ remark(outcome) }}</p>
        </li>
      </ul>
      <div v-else-if="planItems.length" class="space-y-2.5 border-t border-line pt-3">
        <div class="flex items-center gap-2 text-[13px] font-semibold"><Trash2 :size="13" /><span class="flex-1">{{ tr('Clean', 'Bersihkan') }}</span>{{ gigabytes(total(planItems)) }}</div>
        <div v-if="worktrees.length" class="flex justify-between gap-3"><span>{{ counted(worktrees.length, 'finished task', 'pekerjaan selesai') }}</span><span class="text-dim">{{ gigabytes(total(worktrees)) }}</span></div>
        <div v-for="item in caches" :key="item.id" class="flex justify-between gap-3"><span class="truncate">{{ item.name }}</span><span class="shrink-0 text-dim">{{ gigabytes(item.bytes) }}</span></div>
      </div>
    </div>
    <p v-if="state.planFailed" class="mt-3 text-[12.5px] text-amber">{{ tr('The plan stopped with an error. Scan again to see what is left.', 'Rencana berhenti karena galat. Pindai ulang untuk melihat sisanya.') }}</p>
    <button :disabled="!isEnabled" class="mt-4 flex h-[50px] items-center justify-center gap-2.5 rounded-[10px] text-[15px] font-semibold"
      :class="isEnabled ? 'bg-brand text-white' : 'cursor-default bg-selected text-dim'" @click="press">
      <LoaderCircle v-if="isBusy" :size="16" class="animate-spin" />{{ label }}
    </button>
    <p class="mt-3.5 text-center text-xs text-dim">{{ tr('Nothing changes until you confirm.', 'Kamu konfirmasi dulu sebelum ada yang berubah.') }}</p>
    <PlanQuestion v-if="asked" :items="asked" @cancel="asked = null" @confirm="confirm" />
  </aside>
</template>
