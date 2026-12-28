<script setup lang="ts">
import { LoaderCircle, RotateCw } from 'lucide-vue-next'
import { computed, onBeforeUnmount, ref } from 'vue'
import type { Reading } from '../../api'
import { ago, gigabytes, memory, tr } from '../../language'
import { scanSystem, state } from '../../state'
import { scanWords } from './scan'
import { season } from '../../season'
import FallingSnow from '../season/FallingSnow.vue'
import ScoreHat from '../season/ScoreHat.vue'
import MiniGraph from './MiniGraph.vue'

const props = defineProps<{ reading: Reading }>()
const usage = computed(() => props.reading.usage)
const of = computed(() => tr('of', 'dari'))

const headline = computed(() => ({
  healthy: tr('Your PC is healthy', 'PC kamu sehat'),
  untidy: tr('Your PC needs tidying', 'PC kamu perlu dirapikan'),
  troubled: tr('Your PC is running out of room', 'PC kamu kehabisan ruang'),
})[props.reading.health.level])

const explanation = computed(() => {
  const { health } = props.reading
  const free = gigabytes(usage.value.diskFree)
  const reasons = health.problems.map((problem) => ({
    disk: tr(`only ${free} of disk is left`, `disk tinggal ${free}`),
    swap: tr('memory is spilling to disk', 'memori sudah meluber ke disk'),
    memory: tr('memory is almost full', 'memori hampir penuh'),
  })[problem])
  if (!reasons.length) return tr('There is plenty of disk space and memory.', 'Ruang disk dan memori masih lega.')
  const text = reasons.length === 1 ? reasons[0]! : reasons.slice(0, -1).join(', ') + tr(' and ', ' dan ') + reasons.at(-1)
  return health.level === 'healthy' ? tr(`Still fine, but ${text}.`, `Masih aman, tapi ${text}.`) : `${text.charAt(0).toUpperCase()}${text.slice(1)}.`
})

const cpu = computed(() => state.cpuHistory.at(-1))
const meters = computed(() => [
  { name: tr('Page file', 'Page file'), value: usage.value.swapUsed ? `${memory(usage.value.swapUsed)} ${of.value} ${memory(usage.value.swapTotal)} GB` : tr('Not used', 'Tidak dipakai'), share: usage.value.swapTotal ? usage.value.swapUsed / usage.value.swapTotal : 0 },
  { name: 'Disk', value: `${gigabytes(usage.value.diskFree)} ${tr('free', 'kosong')}`, share: 1 - usage.value.diskFree / usage.value.diskTotal },
])

const now = ref(Date.now())
const clock = setInterval(() => { now.value = Date.now() }, 20_000)
onBeforeUnmount(() => clearInterval(clock))
const scanned = computed(() => !state.scannedAt ? '' : now.value - state.scannedAt < 60_000 ? tr('Scanned just now', 'Baru saja dipindai') : tr('Scanned ', 'Dipindai ') + ago(state.scannedAt / 1000))
</script>

<template>
  <div class="relative isolate flex flex-col gap-5 wide:flex-row wide:items-center wide:gap-11">
    <FallingSnow v-if="season === 'christmas'" />
    <div class="flex items-center gap-6 wide:gap-11">
      <strong data-dry class="relative text-[84px] leading-none tracking-[-0.04em] tabular-nums wide:text-[104px]" :aria-label="tr(`Score ${reading.health.value} out of 100`, `Skor ${reading.health.value} dari 100`)">{{ reading.health.value }}
        <!-- Sized to the digits, so they fit in a narrow window too. -->
        <ScoreHat v-if="season" :season="season" class="-top-[0.36em] -left-[0.12em] w-[0.73em]" />
        <svg v-if="season === 'christmas'" viewBox="0 0 146 18" preserveAspectRatio="none" aria-hidden="true" class="pointer-events-none absolute -bottom-[0.02em] -left-3 h-[0.17em] w-[calc(100%+24px)] overflow-visible"><path d="M0 17C15 15 29 2 53 6C70 10 85 0 105 5C123 9 134 16 146 17Z" fill="#fff" stroke="var(--snow-edge)" stroke-width="1.2" vector-effect="non-scaling-stroke" /></svg>
      </strong>
      <div data-dry class="max-w-[480px]">
        <h1 class="text-[26px] leading-tight font-bold tracking-tight wide:text-[30px]">{{ headline }}</h1>
        <p class="mt-2 text-[15px] text-dim">{{ explanation }}</p>
        <!-- Right under what it found, where the eye already is. -->
        <div class="mt-4 flex h-[42px] items-center gap-3.5 text-sm text-dim">
          <template v-if="state.scanStep"><LoaderCircle :size="16" class="animate-spin" />{{ scanWords[state.scanStep].title() }}</template>
          <template v-else>
            <button type="button" data-tour="scan" :disabled="state.isRunningPlan" :title="tr('Looks at everything again. Nothing is deleted.', 'Memeriksa semuanya lagi. Tidak ada yang dihapus.')" class="flex h-[42px] shrink-0 items-center gap-2 rounded-[11px] bg-brand px-5 text-[15px] font-semibold text-white hover:bg-brand/90 disabled:opacity-45" @click="scanSystem"><RotateCw :size="17" />{{ tr('Scan system', 'Pindai sistem') }}</button>
            <span :class="{ 'text-amber': state.scanFailed }">{{ state.scanFailed ? tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') : scanned }}</span>
          </template>
        </div>
      </div>
    </div>
    <div data-dry class="flex gap-[18px] wide:ml-auto">
      <MiniGraph label="CPU" :value="cpu ? `${Math.round(cpu.share * 100)}%` : '…'" :points="state.cpuHistory" class="text-blue" />
      <MiniGraph :label="tr('Memory', 'Memori')" :value="`${memory(usage.memoryUsed)} ${of} ${memory(usage.memoryTotal, 0)} GB`" :points="state.memoryHistory.map(({ at, used }) => ({ at, share: used / usage.memoryTotal }))" class="text-green" />
      <div v-for="meter in meters" :key="meter.name" class="w-40">
        <p class="mb-1.5 flex items-baseline justify-between gap-1 text-[12.5px] whitespace-nowrap text-dim">{{ meter.name }}<strong class="truncate text-sm font-semibold text-ink tabular-nums">{{ meter.value }}</strong></p>
        <div class="h-1 overflow-hidden rounded-full bg-track"><i class="block h-full rounded-full" :class="meter.share > 0.85 ? 'bg-red' : 'bg-ink'" :style="{ width: `${meter.share * 100}%` }" /></div>
      </div>
    </div>
  </div>
</template>
