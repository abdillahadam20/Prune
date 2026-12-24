<script setup lang="ts">
import { Check, Folder, X } from '@lucide/vue'

/** Files or folders with a verdict each: `go` may be deleted, `stay` may not. Without one it is only a list. */
defineProps<{ rows: { name: string, note: string, verdict?: string, tone?: 'go' | 'stay' }[] }>()
const looks = {
  go: { icon: Check, tile: 'bg-primary text-white', text: 'text-primary' },
  stay: { icon: X, tile: 'bg-destructive text-white', text: 'text-destructive' },
  plain: { icon: Folder, tile: 'bg-sky text-white', text: '' },
}
</script>

<template>
  <div class="mt-7 rounded-[24px] bg-muted bg-dots p-5 max-sm:p-3">
    <div v-for="row in rows" :key="row.name" class="mt-2.5 flex items-center gap-4 rounded-[14px] bg-white px-4 py-3.5 first:mt-0">
      <span class="grid size-9 shrink-0 place-items-center rounded-[10px]" :class="looks[row.tone ?? 'plain'].tile"><component :is="looks[row.tone ?? 'plain'].icon" class="size-5" :stroke-width="2.5" aria-hidden="true" /></span>
      <div class="min-w-0 flex-1 sm:flex sm:items-center sm:justify-between sm:gap-6">
        <div class="min-w-0">
          <b class="block font-mono text-[15px] font-semibold break-words">{{ row.name }}</b>
          <span class="block text-[15px] text-muted-foreground">{{ row.note }}</span>
        </div>
        <b v-if="row.verdict" class="block shrink-0 text-[15px] font-semibold sm:max-w-[17em] sm:text-right" :class="looks[row.tone ?? 'plain'].text">{{ row.verdict }}</b>
      </div>
    </div>
  </div>
</template>
