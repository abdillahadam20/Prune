<script setup lang="ts">
import { Check, ChevronRight, Plus } from 'lucide-vue-next'
import { computed } from 'vue'
import type { FolderEntry, FolderGroup } from '../../api'
import { browser, isTicked, setTicked } from '../../browser'
import { color } from '../../colors'
import { bytesOf, fileGroups } from '../../files'
import { counted, gigabytes, tr } from '../../language'
import { state } from '../../state'
import FilePreview from './FilePreview.vue'

const props = defineProps<{ group: FolderGroup; entries: FolderEntry[] }>()
const ticked = computed(() => props.entries.filter(isTicked).length)
const isAll = computed(() => ticked.value === props.entries.length)
/** Pictures say more than symbols, so those come first. */
const samples = computed(() => {
  const isSeen = (entry: FolderEntry) => entry.kind === 'picture' || entry.kind === 'video'
  return [...props.entries.filter(isSeen), ...props.entries.filter((entry) => !isSeen(entry))].slice(0, 3)
})
const label = computed(() => isAll.value ? tr('Ticked', 'Dicentang') : ticked.value ? tr(`${ticked.value} ticked`, `${ticked.value} dicentang`) : tr('Tick all', 'Centang semua'))
</script>

<template>
  <section class="flex h-[250px] min-w-0 flex-col rounded-[15px] border-2 p-3.5" :class="ticked ? 'border-accent' : 'border-transparent'" :style="{ background: color(fileGroups[group].tint, 0.13) }">
    <button type="button" class="flex min-h-0 w-full flex-1 flex-col justify-start text-left" :title="tr('See what is in this group', 'Lihat isi kelompok ini')" @click="browser.group = group">
      <span class="flex gap-[7px]"><FilePreview v-for="entry in samples" :key="entry.path" :entry="entry" :symbol-size="24" is-on-card class="h-20 min-w-0 flex-1 rounded-[9px]" /></span>
      <span class="mt-3 block truncate text-base font-semibold">{{ fileGroups[group].title() }}</span>
      <span class="mt-0.5 line-clamp-3 text-[12.5px] leading-[17px] text-dim">{{ counted(entries.length, 'item', 'isi') }}. {{ fileGroups[group].reason() }}</span>
    </button>
    <div class="mt-2 flex items-center justify-between gap-1.5">
      <!-- What nothing speaks against is for the user to go through. -->
      <button v-if="group === 'rest'" type="button" class="flex h-8 items-center gap-1.5 rounded-[9px] bg-surface px-3 text-[13px] font-semibold whitespace-nowrap" @click="browser.group = group"><ChevronRight :size="13" :stroke-width="2.5" />{{ tr('Look inside', 'Lihat isinya') }}</button>
      <button v-else type="button" :disabled="state.isRunningPlan" :aria-label="`${fileGroups[group].title()}: ${label}`" class="flex h-8 items-center gap-1.5 rounded-[9px] px-3 text-[13px] font-semibold whitespace-nowrap disabled:opacity-45" :class="ticked ? 'bg-brand text-white' : 'bg-surface'" @click="setTicked(entries, !isAll)">
        <component :is="ticked ? Check : Plus" :size="13" :stroke-width="2.5" />{{ label }}
      </button>
      <span class="truncate text-xl font-bold tabular-nums">{{ gigabytes(bytesOf(entries)) }}</span>
    </div>
  </section>
</template>
