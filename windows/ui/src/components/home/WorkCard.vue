<script setup lang="ts">
import { computed } from 'vue'
import type { Category } from '../../api'
import { ago, counted, tr } from '../../language'
import { openWork, state } from '../../state'
import { displayName } from '../../wording'
import HomeCard from './HomeCard.vue'
import StatBox from './StatBox.vue'

const looks: Record<Category, { text: string; dot: string }> = { active: { text: 'text-blue', dot: 'bg-blue' }, needsCheck: { text: 'text-amber', dot: 'bg-amber' }, done: { text: 'text-green', dot: 'bg-green' } }
const count = (category: Category) => openWork.value.filter((item) => item.category === category).length
const boxes = computed(() => [
  { id: 'active' as Category, label: tr('in progress', 'sedang dikerjakan') }, { id: 'needsCheck' as Category, label: tr('needs a look', 'perlu dicek') }, { id: 'done' as Category, label: tr('finished', 'selesai') },
])
const latest = computed(() => [...openWork.value].sort((a, b) => (b.lastCommit ?? 0) - (a.lastCommit ?? 0)).slice(0, 2))
const summary = computed(() => !state.work ? tr('Looking for your projects…', 'Mencari pekerjaan kamu…') : openWork.value.length
  ? `${openWork.value.length} ${tr('open in ', 'terbuka di ')}${counted(new Set(openWork.value.map((item) => item.repo)).size, 'project', 'proyek')}` : tr('No open work', 'Tidak ada pekerjaan terbuka'))
</script>

<template>
  <HomeCard section="work" icon-class="text-blue" class="bg-blue/14">
    <span class="mt-1 truncate text-[13px] text-dim">{{ summary }}</span>
    <span class="mt-3 flex gap-2.5"><StatBox v-for="box in boxes" :key="box.id" :count="count(box.id)" :label="box.label" :tint="looks[box.id].text" /></span>
    <span class="mt-3 block space-y-0.5">
      <span v-for="item in latest" :key="item.worktree.path" class="flex h-[26px] items-center gap-2.5 text-[13.5px]"><i class="size-2 shrink-0 rounded-full" :class="looks[item.category].dot" /><span class="min-w-0 flex-1 truncate font-medium">{{ displayName(item) }}</span><span class="text-[13px] text-dim">{{ item.lastCommit ? ago(item.lastCommit) : '' }}</span></span>
    </span>
  </HomeCard>
</template>
