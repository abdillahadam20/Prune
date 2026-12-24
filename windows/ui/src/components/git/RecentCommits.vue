<script setup lang="ts">
import { computed, shallowRef, watch } from 'vue'
import { git, showHistory } from '../../git'
import { loadHistory, width, type HistoryRow } from '../../history'
import { ago, tr } from '../../language'
import CommitRow from './CommitRow.vue'

/** The newest commits under the changed file, with a way to the whole history. */
const rows = shallowRef<HistoryRow[]>([])
let asked = 0
watch([() => git.repo, () => git.changes], async ([repo], [before]) => {
  const ask = ++asked
  if (repo !== before) rows.value = []
  // Enough commits behind the ones shown for the branch lines to be right.
  const read = repo ? await loadHistory(repo, null, 30).catch(() => null) : null
  if (ask === asked) rows.value = read?.rows.slice(0, 3) ?? []
}, { immediate: true })
const lanes = computed(() => width(rows.value))
</script>

<template>
  <section class="shrink-0 border-t border-line px-4 pt-3.5 pb-2.5">
    <h2 class="flex justify-between px-3 pb-1 text-[15px] font-semibold">History<button type="button" class="text-[13px] font-semibold text-accent" @click="git.tab = 'history'">{{ tr('See all', 'Lihat semua') }}</button></h2>
    <!-- These come from every branch, so the one picked may not be on the current branch. -->
    <CommitRow v-for="row in rows" :key="row.commit.hash" :row="row" :lanes="lanes" :time="ago(row.commit.date)" :is-selected="false" @click="showHistory('all', row.commit.hash)" />
  </section>
</template>
