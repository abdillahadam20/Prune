<script setup lang="ts">
import { Check, Layers, Lock, Pencil } from 'lucide-vue-next'
import { computed, ref, watch } from 'vue'
import type { Category, WorkItem } from '../api'
import { color } from '../colors'
import GroupHeader from '../components/GroupHeader.vue'
import ScanButton from '../components/ScanButton.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { counted, gigabytes, tr } from '../language'
import { cleanItems, isPlanned, openTaskItems, openWork, planItems, rescan, state, toggle, total } from '../state'
import { displayName, groups, reason, removalBlocker, subtitle } from '../wording'

const title = computed(() => {
  if (!state.work) return tr('Work', 'Pekerjaan')
  if (!openWork.value.length) return tr('No open work', 'Tidak ada pekerjaan terbuka')
  const projects = new Set(openWork.value.map((item) => item.repo)).size
  return counted(openWork.value.length, 'open task', 'pekerjaan terbuka') + tr(' in ', ' di ') + counted(projects, 'project', 'proyek')
})
type Filter = 'all' | Category
const filter = ref<Filter>('all')
const of = (category: Category) => openWork.value.filter((item) => item.category === category)
const cards = computed(() => [
  { id: 'all' as Filter, icon: Layers, title: tr('All', 'Semua'), note: tr('every open task', 'semua yang terbuka'), count: openWork.value.length },
  { id: 'active' as Filter, icon: Pencil, title: tr('In progress', 'Dikerjakan'), note: tr('still open', 'masih terbuka'), count: of('active').length },
  { id: 'needsCheck' as Filter, icon: Lock, title: tr('Needs a look', 'Perlu dicek'), note: tr('check before deleting', 'cek sebelum dihapus'), count: of('needsCheck').length },
  { id: 'done' as Filter, icon: Check, title: tr('Finished', 'Selesai'), note: tr('safe to delete', 'aman dihapus'), count: of('done').length },
].map(({ count, ...card }) => ({ ...card, value: String(count), isEnabled: count > 0 })))
watch(cards, (now) => { if (!now.find((card) => card.id === filter.value)?.isEnabled) filter.value = 'all' })
const lists = computed(() => (['active', 'needsCheck', 'done'] as Category[])
  .filter((category) => filter.value === 'all' || filter.value === category)
  .map((category) => ({ category, ...groups[category], items: of(category) }))
  .filter((list) => list.items.length))

/** What is ticked here, biggest first and fading out. */
const panel = computed(() => {
  const picked = planItems.value.filter((item) => item.work).sort((a, b) => b.bytes - a.bytes)
  const unfinished = picked.filter((item) => item.isOpenTask).length
  const parts = picked.slice(0, 5).map((item, index) => ({ name: item.name, bytes: item.bytes, color: color(item.isOpenTask ? 'blue' : 'green', Math.max(1 - index * 0.22, 0.25)) }))
  const rest = total(picked.slice(5))
  if (rest) parts.push({ name: tr('Others', 'Lainnya'), bytes: rest, color: color('faint') })
  const said = [...(unfinished ? [`${unfinished} ${tr('not finished', 'belum selesai')}`] : []), ...(picked.length > unfinished ? [`${picked.length - unfinished} ${tr('finished', 'sudah selesai')}`] : [])]
  return {
    headline: gigabytes(total(picked)),
    caption: said.join(tr(' and ', ' dan ')) || tr('Nothing ticked yet', 'Belum ada yang dicentang'),
    bar: parts.length ? parts.map(({ bytes, color }) => ({ share: bytes, color })) : [{ share: 1, color: color('track') }],
    lines: parts.map(({ name, bytes, color }) => ({ name, color, value: gigabytes(bytes) })),
    note: unfinished ? tr('Branches of unfinished work are kept. You choose next: the Recycle Bin, or delete for good.', 'Branch pekerjaan yang belum selesai tetap disimpan. Nanti kamu pilih: ke Recycle Bin atau hapus permanen.')
      : tr('Only copies of merged work start ticked.', 'Yang tercentang otomatis hanya salinan yang sudah digabung.'),
  }
})

/** The plan below removes what is ticked, after asking. */
const planned = (item: WorkItem) => [...cleanItems.value, ...openTaskItems.value].find((row) => row.path === item.worktree.path && row.work)
const blocker = (item: WorkItem) => item.category === 'done' ? null : removalBlocker(item)
</script>

<template>
  <ScreenHeader :title="title" :subtitle="tr('Each task is a copy of a project (a git worktree) opened for one job.', 'Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.')">
    <ScanButton :is-busy="state.scanStep !== null" @scan="rescan" />
  </ScreenHeader>
  <p v-if="state.scanFailed" class="text-amber">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</p>
  <p v-else-if="!state.work" class="text-dim">{{ tr('Looking for your projects…', 'Mencari pekerjaan kamu…') }}</p>
  <template v-if="openWork.length">
    <ToolCards v-model="filter" :cards="cards" class="mb-6" />
    <SplitView>
      <section v-for="list in lists" :key="list.category" class="mb-8">
        <GroupHeader :title="list.title()" :remark="list.category === 'done' ? tr('ticked ones are in the plan', 'yang dicentang masuk rencana') : counted(list.items.length, 'task', 'pekerjaan')" />
        <component :is="planned(item) ? 'label' : 'div'" v-for="item in list.items" :key="item.worktree.path" :title="item.worktree.path" class="flex items-center gap-3.5 border-b border-line py-3">
          <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :disabled="!planned(item) || state.isRunningPlan" :title="blocker(item) ?? undefined" :aria-label="displayName(item)" :checked="!!planned(item) && isPlanned(planned(item)!)" @change="toggle(planned(item)!)" />
          <span class="grid size-8 shrink-0 place-items-center rounded-lg" :class="list.tint"><component :is="list.icon" :size="15" :stroke-width="2.25" /></span>
          <div class="min-w-0 flex-1"><p class="truncate text-[15px] font-medium">{{ displayName(item) }}</p><p class="truncate text-[12.5px] text-dim">{{ subtitle(item) }}</p></div>
          <p class="w-[200px] shrink-0 text-[13px] text-dim">{{ reason(item) }}</p>
          <p class="w-16 shrink-0 text-right text-[15px] font-medium">{{ planned(item) ? gigabytes(planned(item)!.bytes) : '' }}</p>
        </component>
      </section>
      <template #panel><SidePanel :title="tr('What you picked', 'Yang kamu pilih')" v-bind="panel" /></template>
    </SplitView>
  </template>
</template>
