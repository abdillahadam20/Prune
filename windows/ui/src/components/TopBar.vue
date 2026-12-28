<script setup lang="ts">
import { ArrowDown, CircleArrowDown, LoaderCircle, MessageSquare, Settings, Signpost, Sparkles } from 'lucide-vue-next'
import { computed, ref, watch } from 'vue'
import { isGivingFeedback } from '../feedback'
import { git, gitRepos, openGit } from '../git'
import { gigabytes, memory, tr } from '../language'
import { go, state, type Section } from '../state'
import { check, install, updates } from '../updates'
import { dressesUp, season } from '../season'
import { chooseGlass, glass } from '../theme'
import { showTour } from '../tour'
import { sections } from '../wording'
import { isLinux } from '../system'
import AskDialog from './AskDialog.vue'
import FeedbackDialog from './FeedbackDialog.vue'
import LanguageSwitch from './LanguageSwitch.vue'
import NewsDialog from './NewsDialog.vue'
import PruneMark from './PruneMark.vue'
import NotchLights from './season/NotchLights.vue'
import ThemeSwitch from './ThemeSwitch.vue'
import SupportLinks from './SupportLinks.vue'
import UpdatedDialog from './UpdatedDialog.vue'
import UpdateRow from './UpdateRow.vue'

/** The window's top bar: the logo, the section notch, the meters and the two controls at the right. */
const showsSettings = ref(false)
const showsNews = ref(false)
/** People without git projects never see Git. */
const shown = computed(() => (Object.keys(sections) as Section[]).filter((id) => id !== 'git' || state.section === 'git' || gitRepos.value.length > 0))

/** Only there when a newer Prune is, so nobody has to look for it in the settings. */
const update = computed(() => updates.step.kind === 'found' || updates.step.kind === 'installing' ? { version: updates.step.version, isBusy: updates.step.kind === 'installing' } : null)
const meters = computed(() => {
  const usage = state.reading?.usage
  // With the update button there is no room left beside the notch.
  if (!usage || update.value || state.section === 'overview') return []
  return [
    { name: tr('Memory', 'Memori'), value: `${memory(usage.memoryUsed)} GB`, share: usage.memoryUsed / usage.memoryTotal },
    { name: 'Disk', value: gigabytes(usage.diskFree), share: 1 - usage.diskFree / usage.diskTotal },
  ]
})

// Why it failed is written in the settings.
watch(() => updates.step.kind, (now, before) => { if (before === 'installing' && now === 'failed') showsSettings.value = true })

function open(section: Section) {
  const first = gitRepos.value[0]
  if (section === 'git' && !git.repo && first) openGit(first)
  go(section)
}
</script>

<template>
  <header class="relative z-30 flex h-[60px] shrink-0 items-center justify-between border-b border-line bg-solid pr-6 pl-5">
    <div class="flex items-center gap-2 text-base font-bold"><PruneMark :is-tree="season === 'christmas'" class="h-[26px]" />Prune
      <!-- A narrow window has no room for it beside the notch. -->
      <span v-if="season" class="ml-1 hidden text-[13px] font-medium whitespace-nowrap wide:inline" :class="season === 'christmas' ? 'text-red' : 'text-amber'">{{ season === 'christmas' ? tr('Merry Christmas', 'Selamat Natal') : tr('Happy New Year', 'Selamat Tahun Baru') }}</span>
    </div>
    <nav data-tour="menu" :aria-label="tr('Sections', 'Menu')" class="absolute top-0 left-1/2 flex h-12 -translate-x-1/2 items-center gap-0.5 rounded-b-[19px] border-x-2 border-b-2 border-notch-edge bg-notch px-[21px]">
      <!-- The flared ends, as on the notch of a laptop. -->
      <svg v-for="side in ['right-full', 'left-full -scale-x-100']" :key="side" width="15" height="15" viewBox="0 0 15 15" class="absolute top-0 text-notch" :class="side" aria-hidden="true"><path d="M0 0H15V15Q15 0 0 0Z" fill="currentColor" /></svg>
      <button v-for="id in shown" :key="id" type="button" :title="sections[id].title()" :aria-label="sections[id].title()" :aria-current="state.section === id ? 'page' : undefined"
        class="flex h-8 items-center justify-center gap-1.5 rounded-full text-[13.5px] font-semibold whitespace-nowrap"
        :class="state.section === id ? 'bg-notch-green px-[15px] text-white' : 'w-[42px] text-notch-icon hover:text-white'" @click="open(id)">
        <component :is="sections[id].icon" :size="17" :stroke-width="1.9" /><span v-if="state.section === id">{{ sections[id].title() }}</span>
      </button>
      <NotchLights v-if="season" :key="season" :season="season" />
    </nav>
    <div class="flex items-center gap-[18px]">
      <div v-for="meter in meters" :key="meter.name" class="hidden w-[110px] text-xs wide:block">
        <div class="mb-[5px] flex justify-between"><span class="text-dim">{{ meter.name }}</span><span class="font-semibold tabular-nums">{{ meter.value }}</span></div>
        <div class="h-1 overflow-hidden rounded-full bg-track"><i class="block h-full rounded-full" :class="meter.share > 0.85 ? 'bg-red' : 'bg-ink'" :style="{ width: `${meter.share * 100}%` }" /></div>
      </div>
      <div class="flex gap-2">
      <button v-if="update" type="button" :disabled="update.isBusy" class="flex h-8 items-center gap-1.5 rounded-[9px] bg-brand px-[11px] text-[13px] font-semibold whitespace-nowrap text-white hover:bg-brand/90" @click="check">
        <component :is="update.isBusy ? LoaderCircle : CircleArrowDown" :size="15" :class="{ 'animate-spin': update.isBusy }" />{{ update.isBusy ? tr('Updating…', 'Memperbarui…') : tr(`Update to ${update.version}`, `Perbarui ke ${update.version}`) }}
      </button>
      <button type="button" :aria-label="tr('Feedback', 'Masukan')" :title="tr('Send feedback to the people who make Prune.', 'Kirim masukan ke pembuat Prune.')" class="flex h-8 items-center gap-1.5 rounded-[9px] bg-accent/12 px-[11px] text-[13px] font-semibold text-accent hover:bg-accent/20" @click="isGivingFeedback = true">
        <MessageSquare :size="14" fill="currentColor" /><span :class="{ 'hidden wide:inline': update }">{{ tr('Feedback', 'Masukan') }}</span>
      </button>
      </div>
      <div class="relative" @keydown.escape="showsSettings = false">
        <button type="button" :title="tr('Settings', 'Pengaturan')" :aria-label="tr('Settings', 'Pengaturan')" data-tour="settings" :aria-expanded="showsSettings" class="relative grid size-8 place-items-center rounded-lg hover:bg-rail" @click="showsSettings = !showsSettings"><Settings :size="18" :stroke-width="1.75" /></button>
        <template v-if="showsSettings">
          <div class="fixed inset-0" @click="showsSettings = false" />
          <div class="absolute top-full right-0 mt-2 w-[280px] space-y-3.5 rounded-xl border border-line bg-solid p-[18px] text-[13px] shadow-xl">
            <UpdateRow />
            <button type="button" class="flex h-5 w-full items-center gap-2" @click="showsNews = true; showsSettings = false"><Sparkles :size="14" class="shrink-0" />{{ tr('What’s new', 'Yang baru') }}</button>
            <button type="button" :disabled="state.isRunningPlan" class="flex h-5 w-full items-center gap-2 disabled:opacity-45" @click="showsSettings = false; showTour(0)"><Signpost :size="14" class="shrink-0" />{{ tr('Take the tour', 'Lihat tur singkat') }}</button>
            <div class="space-y-2"><p>{{ tr('Support Prune', 'Dukung Prune') }}</p><SupportLinks /></div>
            <ThemeSwitch />
            <label class="flex h-5 items-center gap-2"><input type="checkbox" :checked="glass" class="size-4 accent-brand" @change="chooseGlass(!glass)">{{ tr('Glass look', 'Efek kaca') }}</label>
            <label class="flex h-5 items-center gap-2" :title="tr('Lights and snow around Christmas and New Year.', 'Lampu dan salju di sekitar Natal dan Tahun Baru.')"><input v-model="dressesUp" type="checkbox" class="size-4 accent-brand">{{ tr('Holiday decorations', 'Hiasan musiman') }}</label>
            <LanguageSwitch />
          </div>
        </template>
      </div>
    </div>
    <AskDialog v-if="updates.isAsking && update" :icon="ArrowDown" :title="tr(`Prune ${update.version} is out`, `Prune ${update.version} sudah ada`)" :action="tr('Update', 'Perbarui')" :cancel="tr('Later', 'Nanti')" @cancel="updates.isAsking = false" @confirm="install">
      {{ isLinux ? tr(`You have ${updates.version}. The download page opens in your browser; install the new version from there.`, `Kamu memakai ${updates.version}. Halaman unduhan akan terbuka di browser, lalu pasang versi barunya dari sana.`) : tr(`You have ${updates.version}. Prune downloads the new version, closes and opens again. Your settings stay.`, `Kamu memakai ${updates.version}. Prune mengunduh versi baru, menutup, lalu terbuka lagi. Pengaturanmu tetap ada.`) }}
    </AskDialog>
    <UpdatedDialog v-if="updates.showsNews" @close="updates.showsNews = false" />
    <NewsDialog v-if="showsNews" @close="showsNews = false" />
    <FeedbackDialog v-if="isGivingFeedback" @close="isGivingFeedback = false" />
  </header>
</template>
