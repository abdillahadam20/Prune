<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { computed } from 'vue'
import { git, MOST_LANES, readHistory, selectCommit, type HistoryRow } from '../../git'
import { ago, tr } from '../../language'
import LaneGraph from './LaneGraph.vue'
import RefTags from './RefTags.vue'

/** Lanes this row needs. */
const width = (row: HistoryRow) => Math.max(row.graph.lane, ...row.graph.incoming, ...row.graph.passing, ...row.graph.outgoing) + 1
const lanes = computed(() => Math.min(Math.max(1, ...git.rows.map(width)), MOST_LANES))
</script>

<template>
  <template v-if="git.repo">
    <p v-if="!git.rows.length" class="flex items-center gap-2.5 px-8 text-dim min-[1320px]:px-14">
      <template v-if="git.isLoadingHistory"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading commits…', 'Membaca commit…') }}</template>
      <template v-else-if="git.historyFailed || git.isUnreadable">{{ tr('Git cannot read this project.', 'Git tidak bisa membaca proyek ini.') }}</template>
      <template v-else>{{ tr('No commits yet.', 'Belum ada commit.') }}</template>
    </p>
    <div v-else class="min-h-0 flex-1 overflow-y-auto px-5 pb-8 min-[1320px]:px-11">
      <button v-for="row in git.rows" :key="row.commit.hash" type="button" :aria-current="row.commit.hash === git.commit ? 'true' : undefined"
        class="flex h-12 w-full items-center gap-3 rounded-lg px-3 text-left" :class="{ 'bg-selected': row.commit.hash === git.commit }"
        @click="selectCommit(row.commit.hash)">
        <LaneGraph :graph="row.graph" :lanes="lanes" />
        <span class="min-w-0 flex-1">
          <span class="flex items-center gap-1.5">
            <RefTags :refs="row.commit.refs" />
            <span class="min-w-0 truncate text-[13.5px]" :class="{ 'font-semibold': row.commit.hash === git.commit }">{{ row.commit.subject }}</span>
          </span>
          <span class="block truncate text-[12px] text-dim">{{ row.commit.author }}, {{ ago(row.commit.date) }}</span>
        </span>
      </button>
      <button v-if="git.hasMore" type="button" :disabled="git.isLoadingHistory"
        class="mx-auto mt-4 flex h-8 items-center gap-1.5 rounded-lg px-3 text-[13px] text-dim hover:bg-rail disabled:opacity-45"
        @click="readHistory(true)">{{ tr('Show older commits', 'Tampilkan commit yang lebih lama') }}</button>
    </div>
  </template>
</template>
