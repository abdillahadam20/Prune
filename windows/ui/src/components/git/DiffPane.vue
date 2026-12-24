<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed, onMounted, ref } from 'vue'
import type { DiffLine } from '../../api'
import { MOST_LINES } from '../../git'
import { tr } from '../../language'

/** Added and removed lines of one file. It is keyed by its file, so a new file starts here again. */
const props = defineProps<{ read: () => Promise<DiffLine[] | null>; empty: string; /** More lines than this wait for a click. */ atFirst?: number }>()

const lines = ref<DiffLine[] | null>(null)
const isTooBig = ref(false)
const failed = ref(false)
const isLoading = ref(true)
const isWhole = ref(false)
const most = computed(() => (isWhole.value ? MOST_LINES : props.atFirst ?? MOST_LINES))

const shown = computed(() => (lines.value ?? []).slice(0, most.value))
const hidden = computed(() => Math.max((lines.value?.length ?? 0) - most.value, 0))
const mark = (kind: DiffLine['kind']) => (kind === 'added' ? '+' : kind === 'removed' ? '−' : ' ')
const tint = (kind: DiffLine['kind']) => (kind === 'added' ? 'text-green' : kind === 'removed' ? 'text-red' : 'text-dim')

onMounted(async () => {
  try {
    const read = await props.read()
    if (read === null) isTooBig.value = true
    else lines.value = read
  } catch { failed.value = true }
  isLoading.value = false
})
</script>

<template>
  <div class="overflow-hidden rounded-lg border border-line bg-surface">
    <p v-if="isLoading" role="status" class="flex items-center gap-2 p-3 text-[12.5px] text-dim"><LoaderCircle :size="13" class="animate-spin" />{{ tr('Reading the changes…', 'Membaca perubahannya…') }}</p>
    <p v-else-if="isTooBig" class="p-3 text-[12.5px] text-dim">{{ tr('Too many changes to show here.', 'Perubahannya terlalu banyak untuk ditampilkan di sini.') }}</p>
    <p v-else-if="failed" class="p-3 text-[12.5px] text-dim">{{ tr('Git could not read this.', 'Git tidak bisa membaca ini.') }}</p>
    <template v-else>
      <p v-if="!shown.length" class="p-3 text-[12.5px] text-dim">{{ empty }}</p>
      <template v-for="(line, index) in shown" :key="index">
        <div v-if="line.kind === 'gap'" class="bg-rail py-px text-center font-mono text-[12px] text-dim">⋯</div>
        <div v-else class="flex gap-2 px-2.5 py-[1.5px] font-mono text-[11.5px] text-ink"
          :class="{ 'bg-green/10': line.kind === 'added', 'bg-red/10': line.kind === 'removed' }">
          <span class="shrink-0 select-none" :class="tint(line.kind)">{{ mark(line.kind) }}</span>
          <span class="min-w-0 flex-1 break-words whitespace-pre-wrap">{{ line.text || ' ' }}</span>
        </div>
      </template>
      <button v-if="hidden && most < MOST_LINES" type="button" class="p-3 text-[12.5px] font-semibold text-accent" @click="isWhole = true">{{ tr('Show the rest', 'Tampilkan sisanya') }}</button>
      <p v-else-if="hidden" class="p-3 text-[12.5px] text-dim">{{ tr(`and ${hidden} more lines`, `dan ${hidden} baris lagi`) }}</p>
    </template>
  </div>
</template>
