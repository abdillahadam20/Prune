<script setup lang="ts">
import { computed } from 'vue'
import type { Category } from '../../api'
import { ago, counted, tr } from '../../language'
import { activeFolders, openWork, state } from '../../state'
import { displayName, folderName } from '../../wording'
import HomeCard from './HomeCard.vue'
import StatBox from './StatBox.vue'

const looks: Record<Category, { text: string; dot: string }> = { active: { text: 'text-blue', dot: 'bg-blue' }, needsCheck: { text: 'text-amber', dot: 'bg-amber' }, done: { text: 'text-green', dot: 'bg-green' } }
const count = (category: Category) => openWork.value.filter((item) => item.category === category).length
const boxes = computed(() => !openWork.value.length ? [{ id: 'active' as Category, label: tr('in progress', 'sedang dikerjakan') }] : [
  { id: 'active' as Category, label: tr('in progress', 'sedang dikerjakan') }, { id: 'needsCheck' as Category, label: tr('needs a look', 'perlu dicek') }, { id: 'done' as Category, label: tr('finished', 'selesai') },
])
/** The two touched last: tasks, or folders for someone who does not use git. */
const latest = computed(() => (openWork.value.length
  ? openWork.value.map((item) => ({ id: item.worktree.path, name: displayName(item), date: item.lastCommit, dot: looks[item.category].dot }))
  : activeFolders.value.map((folder) => ({ id: folder.path, name: folderName(folder.path), date: folder.latest.changedAt as number | null, dot: looks.active.dot }))
).sort((a, b) => (b.date ?? 0) - (a.date ?? 0)).slice(0, 2))
const summary = computed(() => !state.work ? tr('Looking for your projects…', 'Mencari pekerjaan kamu…') : openWork.value.length
  ? `${openWork.value.length} ${tr('open in ', 'terbuka di ')}${counted(new Set(openWork.value.map((item) => item.repo)).size, 'project', 'proyek')}` : `${counted(activeFolders.value.length, 'folder', 'folder')} ${tr('in progress', 'sedang dikerjakan')}`)
</script>

<template>
  <HomeCard section="work" icon-class="text-blue" class="bg-blue/14">
    <span class="mt-1 truncate text-[13px] text-dim">{{ summary }}</span>
    <span class="mt-3 flex gap-2.5"><StatBox v-for="box in boxes" :key="box.id" :count="openWork.length ? count(box.id) : activeFolders.length" :label="box.label" :tint="looks[box.id].text" /></span>
    <span class="mt-3 block space-y-0.5">
      <span v-for="item in latest" :key="item.id" class="flex h-[26px] items-center gap-2.5 text-[13.5px]"><i class="size-2 shrink-0 rounded-full" :class="item.dot" /><span class="min-w-0 flex-1 truncate font-medium">{{ item.name }}</span><span class="text-[13px] text-dim">{{ item.date ? ago(item.date) : '' }}</span></span>
    </span>
  </HomeCard>
</template>
