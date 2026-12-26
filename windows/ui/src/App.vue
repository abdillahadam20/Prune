<script setup lang="ts">
import { computed, onMounted, watch } from 'vue'
import { browser } from './browser'
import { loadDrives } from './disk'
import PlanBar from './components/PlanBar.vue'
import GlassOffer from './components/GlassOffer.vue'
import TopBar from './components/TopBar.vue'
import TourDialog from './components/TourDialog.vue'
import CleanScreen from './screens/CleanScreen.vue'
import DiskScreen from './screens/DiskScreen.vue'
import GitScreen from './screens/GitScreen.vue'
import OptimizeScreen from './screens/OptimizeScreen.vue'
import OverviewScreen from './screens/OverviewScreen.vue'
import UninstallScreen from './screens/UninstallScreen.vue'
import WelcomeScreen from './screens/WelcomeScreen.vue'
import WorkScreen from './screens/WorkScreen.vue'
import { loadDevice, rescan, state, watchApps, watchUsage } from './state'
import { glassOffer } from './theme'
import { tour } from './tour'
import { watchUpdates } from './updates'

onMounted(() => {
  void loadDrives()
  void loadDevice()
  void watchUsage()
  void watchApps()
  if (state.hasStarted) void rescan()
})

const isFirstVisit = !state.hasStarted
// Nothing goes online before the user has said yes on the first screen.
watch(() => state.hasStarted, (hasStarted) => { if (hasStarted) void watchUpdates(isFirstVisit) }, { immediate: true })

/** Git has its own buttons and needs the room. Home only shows a plan that runs or just ran. */
const showsPlan = computed(() => state.section === 'overview' ? state.isRunningPlan || state.results !== null : state.section !== 'git')

// Not on the very first visit: that one has the tour.
const offersGlass = computed(() => state.section === 'overview' && glassOffer.value !== 'done' && tour.value === null && !isFirstVisit && !state.isScanningSystem)
</script>

<template>
  <WelcomeScreen v-if="!state.hasStarted" />
  <div v-else class="flex h-full flex-col">
    <TopBar />
    <!-- Keyed, so every screen and every page on it starts at its top. -->
    <main :key="`${state.section} ${state.openedWork ?? ''} ${browser.path.join('|')} ${browser.group ?? ''}`" class="min-h-0 flex-1" :class="state.section === 'git' ? 'flex overflow-hidden' : 'overflow-y-auto px-8 pt-[26px] pb-8 wide:px-12'">
      <OverviewScreen v-if="state.section === 'overview'" />
      <WorkScreen v-else-if="state.section === 'work'" />
      <GitScreen v-else-if="state.section === 'git'" />
      <OptimizeScreen v-else-if="state.section === 'optimize'" />
      <UninstallScreen v-else-if="state.section === 'uninstall'" />
      <DiskScreen v-else-if="state.section === 'disk'" />
      <CleanScreen v-else />
    </main>
    <PlanBar v-if="showsPlan" data-tour="plan" />
    <GlassOffer v-if="offersGlass" />
    <TourDialog v-if="tour !== null" />
  </div>
</template>
