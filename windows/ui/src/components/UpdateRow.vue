<script setup lang="ts">
import { Check, CircleArrowDown, LoaderCircle, RotateCw } from 'lucide-vue-next'
import { computed } from 'vue'
import { openReleasePage } from '../api'
import { tr } from '../language'
import { check, checksDaily, problemText, updates } from '../updates'

/** The update line in the settings: looks when clicked, and says why something failed. */
const isBusy = computed(() => updates.step.kind === 'checking' || updates.step.kind === 'installing')
const isFound = computed(() => updates.step.kind === 'found')
const label = computed(() => {
  const { step } = updates
  switch (step.kind) {
    case 'idle': return tr('Check for updates', 'Cek pembaruan')
    case 'checking': return tr('Checking…', 'Mengecek…')
    case 'newest': return tr('Up to date', 'Sudah terbaru')
    case 'found': return tr(`Update to ${step.version}`, `Perbarui ke ${step.version}`)
    case 'installing': return tr('Updating…', 'Memperbarui…')
    case 'failed': return tr('Try again', 'Coba lagi')
  }
})
const icon = computed(() => isBusy.value ? LoaderCircle : isFound.value ? CircleArrowDown : updates.step.kind === 'newest' ? Check : RotateCw)
</script>

<template>
  <div class="space-y-2.5">
    <button type="button" :disabled="isBusy" class="flex w-full items-center gap-2" :class="isFound ? 'h-[34px] rounded-[9px] bg-brand px-[11px] font-semibold text-white' : 'h-5'" @click="check">
      <component :is="icon" :size="14" class="shrink-0" :class="{ 'animate-spin': isBusy }" /><span class="flex-1 text-left">{{ label }}</span><span v-if="!isFound" class="text-dim">{{ updates.version }}</span>
    </button>
    <div v-if="updates.step.kind === 'failed'" role="status" class="text-xs"><p class="text-amber">{{ problemText(updates.step.problem) }}</p><button v-if="updates.step.problem !== 'offline'" type="button" class="mt-1 font-medium text-accent" @click="openReleasePage()">{{ tr('Open the download page', 'Buka halaman unduhan') }}</button></div>
    <label class="flex cursor-pointer items-center gap-2" :title="tr('Prune asks GitHub once a day.', 'Prune bertanya ke GitHub sekali sehari.')"><input v-model="checksDaily" type="checkbox" class="size-4 accent-brand" />{{ tr('Check for updates every day', 'Cek pembaruan tiap hari') }}</label>
  </div>
</template>
