<script setup lang="ts">
import { onMounted } from 'vue'
import AppSidebar from './components/AppSidebar.vue'
import PlanPanel from './components/PlanPanel.vue'
import CleanScreen from './screens/CleanScreen.vue'
import OverviewScreen from './screens/OverviewScreen.vue'
import WelcomeScreen from './screens/WelcomeScreen.vue'
import WorkScreen from './screens/WorkScreen.vue'
import { rescan, state, watchUsage } from './state'

onMounted(() => {
  void watchUsage()
  if (state.hasStarted) void rescan()
})
</script>

<template>
  <WelcomeScreen v-if="!state.hasStarted" />
  <div v-else class="flex h-full">
    <AppSidebar />
    <main class="min-w-0 flex-1 overflow-y-auto border-l border-line px-8 pt-12 pb-12 min-[1320px]:px-14">
      <OverviewScreen v-if="state.section === 'overview'" />
      <WorkScreen v-else-if="state.section === 'work'" />
      <CleanScreen v-else />
    </main>
    <PlanPanel />
  </div>
</template>
