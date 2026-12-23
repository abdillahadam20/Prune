<script setup lang="ts">
import { ArrowUpRight, GitBranch, GitGraph, Grid2x2, House, MemoryStick, MessageSquare, PackageX, Trash2 } from 'lucide-vue-next'
import { computed } from 'vue'
import { openFeedback } from '../api'
import { git, gitRepos, openGit } from '../git'
import { gigabytes, language, memory, tr } from '../language'
import { cleanItems, openWork, refreshApps, refreshInstalled, state, total, type Section } from '../state'
import LanguageSwitch from './LanguageSwitch.vue'
import PruneMark from './PruneMark.vue'

/** People without git projects never see Git. */
const rows = computed(() => [
  { id: 'overview' as Section, icon: House, title: tr('Overview', 'Ringkasan'), detail: '' },
  { id: 'work' as Section, icon: GitBranch, title: tr('Work', 'Pekerjaan'), detail: state.work ? String(openWork.value.length) : '' },
  { id: 'git' as Section, icon: GitGraph, title: 'Git', detail: '' },
  { id: 'clean' as Section, icon: Trash2, title: tr('Clean', 'Bersihkan'), detail: cleanItems.value.length ? gigabytes(total(cleanItems.value)) : '' },
  { id: 'optimize' as Section, icon: MemoryStick, title: tr('Optimize', 'Optimalkan'), detail: '' },
  { id: 'uninstall' as Section, icon: PackageX, title: 'Uninstall', detail: '' },
  { id: 'disk' as Section, icon: Grid2x2, title: tr('Disk map', 'Jelajah disk'), detail: '' },
].filter((row) => row.id !== 'git' || state.section === 'git' || gitRepos.value.length > 0))

const meters = computed(() => {
  const usage = state.reading?.usage
  if (!usage) return []
  const of = tr('of', 'dari')
  return [
    { name: tr('Memory', 'Memori'), value: `${memory(usage.memoryUsed)} ${of} ${memory(usage.memoryTotal, 0)} GB`, share: usage.memoryUsed / usage.memoryTotal },
    {
      name: tr('Page file', 'Page file'), share: usage.swapTotal ? usage.swapUsed / usage.swapTotal : 0,
      value: usage.swapTotal ? `${memory(usage.swapUsed)} ${of} ${memory(usage.swapTotal)} GB` : tr('Not used', 'Tidak dipakai'),
    },
    { name: 'Disk', value: `${gigabytes(usage.diskFree)} ${tr('free', 'kosong')}`, share: 1 - usage.diskFree / usage.diskTotal },
  ]
})

function go(section: Section) {
  if (section === 'git' && !git.repo) {
    const first = gitRepos.value[0]
    if (first) openGit(first)
  }
  if (section === 'optimize') void refreshApps()
  if (section === 'uninstall') void refreshInstalled()
  state.section = section
}
</script>

<template>
  <nav class="flex w-[232px] shrink-0 flex-col bg-rail px-3 pt-8 pb-5">
    <div class="mb-3 flex items-center gap-2.5 pl-3.5 text-xl font-bold"><PruneMark class="h-[34px]" />Prune</div>
    <button v-for="row in rows" :key="row.id" :aria-current="state.section === row.id ? 'page' : undefined"
      class="mb-1.5 flex h-[34px] items-center gap-2.5 rounded-lg px-3 text-[14.5px]"
      :class="state.section === row.id ? 'bg-selected font-semibold' : 'text-dim hover:bg-selected/50'" @click="go(row.id)">
      <component :is="row.icon" :size="17" :stroke-width="1.75" class="mx-0.5" />
      <span class="flex-1 text-left">{{ row.title }}</span>
      <span class="text-[12.5px] font-normal text-dim">{{ row.detail }}</span>
    </button>
    <div class="mt-auto space-y-5 px-3 text-[12.5px]">
      <div v-for="meter in meters" :key="meter.name">
        <div class="mb-1.5 flex justify-between"><span class="text-dim">{{ meter.name }}</span><span class="font-medium">{{ meter.value }}</span></div>
        <div class="h-1 overflow-hidden rounded-full bg-track">
          <div class="h-full rounded-full" :class="meter.share > 0.85 ? 'bg-red' : 'bg-ink'" :style="{ width: `${meter.share * 100}%` }" />
        </div>
      </div>
      <button type="button" class="flex w-full items-center gap-2 hover:text-brand" :title="tr('Opens a page in your browser. Prune sends nothing by itself.', 'Membuka halaman di browser. Prune sendiri tidak mengirim apa pun.')" @click="openFeedback(language === 'id')">
        <MessageSquare :size="14" /><span class="flex-1 text-left">{{ tr('Send feedback', 'Kirim masukan') }}</span><ArrowUpRight :size="12" class="text-dim" />
      </button>
      <LanguageSwitch />
    </div>
  </nav>
</template>
