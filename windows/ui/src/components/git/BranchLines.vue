<script setup lang="ts">
import { Layers } from 'lucide-vue-next'
import { computed, reactive } from 'vue'
import type { BranchLine } from '../../api'
import { color } from '../../colors'
import { git, showHistory } from '../../git'
import { groupOf, tintOf, type LineGroup } from '../../history'
import { ago, tr } from '../../language'

/** The project's branches at the left of the history, by how far along they are. */
const props = defineProps<{ lines: BranchLine[]; /** Null when all branches are shown together. */ chosen: BranchLine | null }>()

const AT_FIRST = 6
const opened = reactive(new Set<LineGroup>())
const titles: Record<LineGroup, () => string> = {
  working: () => tr('In progress', 'Sedang dikerjakan'),
  main: () => tr('Main version', 'Versi utama'),
  joined: () => tr('Nothing left to merge', 'Sudah masuk semua'),
}
const isHere = (line: BranchLine) => line.name === git.copy?.branch
const groups = computed(() => (['working', 'main', 'joined'] as LineGroup[]).map((id) => {
  const members = props.lines.filter((line) => groupOf(line) === id).sort((a, b) => Number(isHere(b)) - Number(isHere(a)))
  const shown = opened.has(id) ? members : members.slice(0, AT_FIRST)
  return { id, shown, more: members.length - shown.length }
}).filter((group) => group.shown.length))
</script>

<template>
  <nav class="space-y-[3px] overflow-y-auto pb-8 [scrollbar-width:none]" :aria-label="tr('Branches', 'Branch')">
    <button type="button" :aria-current="chosen ? undefined : 'true'" class="flex h-10 w-full items-center gap-2.5 rounded-[10px] px-3 text-[14px] font-semibold" :class="chosen ? 'bg-rail hover:bg-selected' : 'bg-selected/75'" @click="showHistory('all')">
      <Layers :size="14" class="shrink-0 text-dim" /><span class="min-w-0 flex-1 truncate text-left">{{ tr('All branches', 'Semua branch') }}</span><span class="text-[12.5px] text-dim">{{ lines.length }}</span>
    </button>
    <template v-for="group in groups" :key="group.id">
      <h3 class="truncate px-3 pt-[15px] pb-[3px] text-[12.5px] font-semibold text-dim">{{ titles[group.id]() }}</h3>
      <button v-for="line in group.shown" :key="line.name" type="button" :title="line.name" :aria-current="line.name === chosen?.name ? 'true' : undefined"
        class="flex min-h-[50px] w-full items-center gap-2.5 rounded-[10px] px-3 py-1.5 text-left" :class="{ 'hover:bg-rail': line.name !== chosen?.name }" :style="line.name === chosen?.name ? { background: color(tintOf(line), 0.13) } : undefined" @click="showHistory({ branch: line.name })">
        <i class="mx-0.5 size-2.5 shrink-0 rounded-full" :style="{ background: color(tintOf(line)) }" />
        <span class="min-w-0 flex-1">
          <span class="line-clamp-2 text-[13.5px] leading-[17px] font-semibold wrap-anywhere">{{ line.name }}</span>
          <span class="block truncate text-[12px] text-dim"><template v-if="isHere(line)">{{ tr('you are here', 'kamu di sini') }}<span class="hidden wide:inline">, {{ ago(line.date) }}</span></template><template v-else>{{ (line.remote ? tr('on the server, ', 'di server, ') : '') + ago(line.date) }}</template></span>
        </span>
        <span v-if="line.ahead && !line.isMain" class="text-[12.5px] font-semibold tabular-nums" :style="{ color: color(tintOf(line)) }">{{ line.ahead }}</span>
      </button>
      <button v-if="group.more" type="button" class="h-[30px] px-3 text-[12.5px] font-semibold text-accent" @click="opened.add(group.id)">{{ tr(`${group.more} more`, `${group.more} lagi`) }}</button>
    </template>
  </nav>
</template>
