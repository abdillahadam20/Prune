<script setup lang="ts">
import { onMounted } from 'vue'
import AppSidebar from './components/AppSidebar.vue'
import PlanPanel from './components/PlanPanel.vue'
import CleanScreen from './screens/CleanScreen.vue'
import DiskScreen from './screens/DiskScreen.vue'
import GitScreen from './screens/GitScreen.vue'
import OptimizeScreen from './screens/OptimizeScreen.vue'
import OverviewScreen from './screens/OverviewScreen.vue'
import UninstallScreen from './screens/UninstallScreen.vue'
import WelcomeScreen from './screens/WelcomeScreen.vue'
import WorkScreen from './screens/WorkScreen.vue'
import { rescan, state, watchApps, watchUsage } from './state'

onMounted(() => {
  void watchUsage()
  void watchApps()
  if (state.hasStarted) void rescan()
})
</script>

<template>
  <WelcomeScreen v-if="!state.hasStarted" />
  <div v-else class="flex h-full">
    <AppSidebar />
    <main class="min-w-0 flex-1 border-l border-line"
      :class="state.section === 'git' ? 'flex overflow-hidden' : 'overflow-y-auto px-8 pt-12 pb-12 min-[1320px]:px-14'">
      <OverviewScreen v-if="state.section === 'overview'" />
      <WorkScreen v-else-if="state.section === 'work'" />
      <GitScreen v-else-if="state.section === 'git'" />
      <OptimizeScreen v-else-if="state.section === 'optimize'" />
      <UninstallScreen v-else-if="state.section === 'uninstall'" />
      <DiskScreen v-else-if="state.section === 'disk'" />
      <CleanScreen v-else />
    </main>
    <!-- Git has its own columns and needs the room. -->
    <PlanPanel v-if="state.section !== 'git'" />
  </div>
</template>
