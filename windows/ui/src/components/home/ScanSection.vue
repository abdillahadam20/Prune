<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import { tr } from '../../language'
import { scanSteps, state } from '../../state'
import GrowingTree from './GrowingTree.vue'
import { season } from '../../season'
import ScanFireworks from '../season/ScanFireworks.vue'
import { remember, scanWords, share } from './scan'

/** Takes the place of the score while the whole system is scanned. */
let started = performance.now()
let frame = 0
const reach = ref(0)
const done = computed(() => state.scanStep ? scanSteps.indexOf(state.scanStep) : scanSteps.length)

watch(() => state.scanStep, (_, old) => {
  if (old) remember(old, (performance.now() - started) / 1000)
  started = performance.now()
  reach.value = 0
})
function draw() {
  if (state.scanStep) reach.value = share(state.scanStep, (performance.now() - started) / 1000)
  frame = requestAnimationFrame(draw)
}
onMounted(draw)
onBeforeUnmount(() => cancelAnimationFrame(frame))
</script>

<template>
  <div>
    <div class="relative flex items-center gap-6 wide:gap-11">
      <GrowingTree :grown="done" class="h-[92px] wide:h-[137px]" />
      <div role="status">
        <h1 class="text-[26px] leading-tight font-bold tracking-tight wide:text-[30px]">{{ state.scanStep ? tr('Checking your PC', 'Memeriksa PC kamu') : tr('Your PC is checked', 'PC kamu sudah diperiksa') }}</h1>
        <p class="mt-2 text-[15px] text-dim">{{ state.scanStep ? scanWords[state.scanStep].title() : tr('Everything below is up to date.', 'Semua angka di bawah sudah yang terbaru.') }}</p>
        <p class="mt-2 text-[13px] text-dim">{{ tr('Scanning only looks. Nothing is deleted.', 'Pindai hanya melihat. Tidak ada yang dihapus.') }}</p>
      </div>
      <!-- In the room the words never reach. -->
      <ScanFireworks v-if="season === 'newYear'" :is-done="!state.scanStep" class="absolute -top-5 right-0 h-[calc(100%+20px)] w-[calc(100%-480px)] wide:w-[calc(100%-600px)]" />
    </div>
    <div class="mt-6 grid grid-cols-4 gap-[3px] text-[12.5px]">
      <div v-for="(step, index) in scanSteps" :key="step" class="min-w-0">
        <div class="h-1.5 overflow-hidden rounded-full" :class="index === done ? 'bg-green/30' : 'bg-selected/60'">
          <!-- Runs to the end once the step is really done. -->
          <div class="relative h-full overflow-hidden rounded-full bg-green" :class="{ 'transition-[width] duration-[450ms] ease-out': index < done }" :style="{ width: index < done ? '100%' : index === done ? `max(${reach * 100}%, 6px)` : '0' }">
            <i v-if="index === done" class="absolute inset-y-0 w-[70px] animate-[shine_2.2s_linear_infinite] bg-linear-to-r from-white/0 via-white/55 to-white/0 motion-reduce:hidden" />
          </div>
        </div>
        <p class="mt-2 truncate" :class="{ 'font-semibold': index === done, 'text-dim': index > done }">{{ scanWords[step].name() }}</p>
        <!-- Old numbers would mislead, so a result shows only after its step. -->
        <p class="h-[18px] truncate text-dim">{{ index < done ? scanWords[step].result() : '' }}</p>
      </div>
    </div>
  </div>
</template>
