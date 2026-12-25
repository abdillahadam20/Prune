<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import CleanCard from '../components/home/CleanCard.vue'
import DeviceStrip from '../components/home/DeviceStrip.vue'
import DiskCard from '../components/home/DiskCard.vue'
import GitCard from '../components/home/GitCard.vue'
import OptimizeCard from '../components/home/OptimizeCard.vue'
import ScanSection from '../components/home/ScanSection.vue'
import ScoreRow from '../components/home/ScoreRow.vue'
import UninstallCard from '../components/home/UninstallCard.vue'
import WorkCard from '../components/home/WorkCard.vue'
import { gitRepos } from '../git'
import { tr } from '../language'
import { state } from '../state'
</script>

<template>
  <ScanSection v-if="state.isScanningSystem" />
  <ScoreRow v-else-if="state.reading" :reading="state.reading" />
  <p v-else class="flex h-[104px] items-center gap-2.5 text-dim"><LoaderCircle :size="16" class="animate-spin" />{{ tr('Reading your PC…', 'Membaca PC kamu…') }}</p>
  <div class="mt-5 space-y-3.5">
    <div class="grid h-[280px] grid-cols-[7fr_5fr] gap-3.5"><CleanCard data-tour="clean" /><DiskCard /></div>
    <div class="grid h-[218px] grid-cols-2 gap-3.5"><OptimizeCard /><UninstallCard /></div>
    <div class="grid h-[232px] gap-3.5" :class="{ 'grid-cols-2': gitRepos.length }"><WorkCard /><GitCard v-if="gitRepos.length" /></div>
    <DeviceStrip />
  </div>
</template>
