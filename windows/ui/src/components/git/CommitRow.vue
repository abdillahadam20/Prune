<script setup lang="ts">
import { GitMerge } from 'lucide-vue-next'
import { computed } from 'vue'
import type { Tint } from '../../colors'
import { laneTint, type HistoryRow } from '../../history'
import { tr } from '../../language'
import LaneGraph from './LaneGraph.vue'
import PersonBadge from './PersonBadge.vue'
import RefTags from './RefTags.vue'

/** One commit. With a second line on a single branch, on one line when all branches are shown together. */
const props = defineProps<{ row: HistoryRow; lanes: number; time: string; /** Set when one branch is shown: its colour. */ tint?: Tint; isSelected: boolean }>()

const commit = computed(() => props.row.commit)
const isQuiet = computed(() => !props.tint && commit.value.parents.length > 1)
const height = computed(() => props.tint ? 60 : isQuiet.value ? 34 : 46)
/** The branch list already names the branches when one of them is shown. */
const refs = computed(() => commit.value.refs.filter((ref) => !props.tint || ref.kind === 'tag'))
const hint = computed(() => [commit.value.subject, commit.value.author, ...(props.row.isUnpushed ? [tr('Not pushed yet', 'Belum di-push')] : [])].join('\n'))
</script>

<template>
  <button type="button" :title="hint" :aria-current="isSelected ? 'true' : undefined" class="flex w-full items-center gap-2.5 rounded-[10px] px-3 text-left" :class="isSelected ? 'bg-selected/75' : 'hover:bg-rail'" :style="{ height: `${height}px` }">
    <LaneGraph :graph="row.graph" :lanes="lanes" :height="height" :tint="tint" :is-hollow="row.isUnpushed" :is-small="isQuiet" />
    <span v-if="isQuiet" class="grid w-[26px] shrink-0 place-items-center text-faint"><GitMerge :size="14" /></span>
    <PersonBadge v-else :name="commit.author" />
    <span class="min-w-0 flex-1">
      <span class="flex items-center gap-2">
        <span class="min-w-0 truncate" :class="[isQuiet ? 'text-[13px] text-dim' : 'text-[14px]', isSelected ? 'font-semibold' : isQuiet ? '' : 'font-medium']">{{ commit.subject }}</span>
        <RefTags :refs="refs" :tint="tint ?? laneTint(row.graph.lane)" />
      </span>
      <span v-if="tint" class="mt-0.5 block truncate text-[12.5px] text-dim">{{ time }}</span>
    </span>
    <span v-if="!tint" class="shrink-0 text-[12.5px] text-dim tabular-nums">{{ time }}</span>
  </button>
</template>
