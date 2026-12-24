<script setup lang="ts">
import { MessageSquare, Settings } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { isGivingFeedback } from '../feedback'
import { git, gitRepos, openGit } from '../git'
import { gigabytes, memory, tr } from '../language'
import { go, state, type Section } from '../state'
import { sections } from '../wording'
import FeedbackDialog from './FeedbackDialog.vue'
import LanguageSwitch from './LanguageSwitch.vue'
import PruneMark from './PruneMark.vue'

/** The window's top bar: the logo, the section notch, the meters and the two controls at the right. */
const showsSettings = ref(false)
/** People without git projects never see Git. */
const shown = computed(() => (Object.keys(sections) as Section[]).filter((id) => id !== 'git' || state.section === 'git' || gitRepos.value.length > 0))

const meters = computed(() => {
  const usage = state.reading?.usage
  if (!usage || state.section === 'overview') return []
  return [
    { name: tr('Memory', 'Memori'), value: `${memory(usage.memoryUsed)} GB`, share: usage.memoryUsed / usage.memoryTotal },
    { name: 'Disk', value: gigabytes(usage.diskFree), share: 1 - usage.diskFree / usage.diskTotal },
  ]
})

function open(section: Section) {
  const first = gitRepos.value[0]
  if (section === 'git' && !git.repo && first) openGit(first)
  go(section)
}
</script>

<template>
  <header class="relative z-30 flex h-[60px] shrink-0 items-center justify-between border-b border-line bg-white pr-6 pl-5">
    <div class="flex items-center gap-2 text-base font-bold"><PruneMark class="h-[26px]" />Prune</div>
    <nav :aria-label="tr('Sections', 'Menu')" class="absolute top-0 left-1/2 flex h-12 -translate-x-1/2 items-center gap-0.5 rounded-b-[19px] bg-logo px-[23px]">
      <!-- The flared ends, as on the notch of a laptop. -->
      <svg v-for="side in ['right-full', 'left-full -scale-x-100']" :key="side" width="15" height="15" viewBox="0 0 15 15" class="absolute top-0 text-logo" :class="side" aria-hidden="true"><path d="M0 0H15V15Q15 0 0 0Z" fill="currentColor" /></svg>
      <button v-for="id in shown" :key="id" type="button" :title="sections[id].title()" :aria-label="sections[id].title()" :aria-current="state.section === id ? 'page' : undefined"
        class="flex h-8 items-center justify-center gap-1.5 rounded-full text-[13.5px] font-semibold whitespace-nowrap"
        :class="state.section === id ? 'bg-green px-[15px] text-white' : 'w-[42px] text-notch hover:text-white'" @click="open(id)">
        <component :is="sections[id].icon" :size="17" :stroke-width="1.9" /><span v-if="state.section === id">{{ sections[id].title() }}</span>
      </button>
    </nav>
    <div class="flex items-center gap-[18px]">
      <div v-for="meter in meters" :key="meter.name" class="hidden w-[110px] text-xs wide:block">
        <div class="mb-[5px] flex justify-between"><span class="text-dim">{{ meter.name }}</span><span class="font-semibold tabular-nums">{{ meter.value }}</span></div>
        <div class="h-1 overflow-hidden rounded-full bg-track"><i class="block h-full rounded-full" :class="meter.share > 0.85 ? 'bg-red' : 'bg-ink'" :style="{ width: `${meter.share * 100}%` }" /></div>
      </div>
      <button type="button" :title="tr('Send feedback to the people who make Prune.', 'Kirim masukan ke pembuat Prune.')" class="flex h-8 items-center gap-1.5 rounded-[9px] bg-brand/12 px-[11px] text-[13px] font-semibold text-brand hover:bg-brand/20" @click="isGivingFeedback = true">
        <MessageSquare :size="14" fill="currentColor" />{{ tr('Feedback', 'Masukan') }}
      </button>
      <div class="relative" @keydown.escape="showsSettings = false">
        <button type="button" :title="tr('Settings', 'Pengaturan')" :aria-label="tr('Settings', 'Pengaturan')" :aria-expanded="showsSettings" class="relative grid size-8 place-items-center rounded-lg hover:bg-rail" @click="showsSettings = !showsSettings"><Settings :size="18" :stroke-width="1.75" /></button>
        <template v-if="showsSettings">
          <div class="fixed inset-0" @click="showsSettings = false" />
          <div class="absolute top-full right-0 mt-2 w-[280px] space-y-2.5 rounded-xl border border-line bg-white p-[18px] text-[13px] shadow-xl">
            <p class="font-semibold">{{ tr('Language', 'Bahasa') }}</p><LanguageSwitch />
          </div>
        </template>
      </div>
    </div>
    <FeedbackDialog v-if="isGivingFeedback" @close="isGivingFeedback = false" />
  </header>
</template>
