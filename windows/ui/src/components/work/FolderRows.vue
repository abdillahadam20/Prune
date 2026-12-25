<script setup lang="ts">
import { Check, Files, Folder, GitBranch } from 'lucide-vue-next'
import type { FolderWork, WorkItem } from '../../api'
import { nameOf, progress, progresses, subtitleOf } from '../../folders'
import { gigabytes, tr } from '../../language'
import { folderItems, openWorkPage, state } from '../../state'
import { displayName, folderName, reason, removalBlocker, subtitle } from '../../wording'
import GroupHeader from '../GroupHeader.vue'
import PlanTick from './PlanTick.vue'
import WorkRow from './WorkRow.vue'

/** Git projects first, then plain folders, in the same row shape as tasks. */
withDefaults(defineProps<{ title: string; remark: string; note: string; folders: FolderWork[]; projects?: WorkItem[] }>(), { projects: () => [] })
const sizeOf = (item: WorkItem) => {
  const found = state.cleanable?.worktrees.find(({ path }) => path === item.worktree.path)
  return found ? gigabytes(found.bytes) : ''
}
const icon = (folder: FolderWork) => (progress(folder) === 'finished' ? Check : folder.isLoose ? Files : Folder)
const planItem = (folder: FolderWork) => folderItems.value.find((item) => item.path === folder.path) ?? null
</script>

<template>
  <section v-if="folders.length || projects.length" class="mb-8">
    <GroupHeader :title="title" :remark="remark" :note="note" />
    <WorkRow v-for="item in projects" :key="item.worktree.path" :icon="GitBranch" tint="text-violet bg-violet/12" :title="displayName(item)" :subtitle="subtitle(item)"
      :reason="reason(item)" :size="sizeOf(item)" :hint="item.worktree.path" @open="openWorkPage(item.worktree.path)">
      <template #tick><PlanTick :item="null" :name="displayName(item)" :blocker="removalBlocker(item)" /></template>
    </WorkRow>
    <WorkRow v-for="folder in folders" :key="folder.path" :icon="icon(folder)" :tint="progresses[progress(folder)].tint" :title="nameOf(folder)" :subtitle="subtitleOf(folder)"
      :reason="tr('latest: ', 'terbaru: ') + folderName(folder.latest.path)" :size="gigabytes(folder.bytes)" :hint="folder.path" @open="openWorkPage(folder.path)">
      <template #tick><PlanTick :item="planItem(folder)" :name="nameOf(folder)" /></template>
    </WorkRow>
  </section>
</template>
