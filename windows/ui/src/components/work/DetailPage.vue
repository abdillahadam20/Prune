<script setup lang="ts">
import { ChevronLeft } from 'lucide-vue-next'
import { onMounted, onUnmounted, type Component } from 'vue'
import { tr } from '../../language'
import { state } from '../../state'

/** What the page of a task and of a folder have in common. */
export interface Fact { icon: Component; label: string; value: string }
defineProps<{ pill: string; icon: Component; tint: string; title: string; subtitle: string; statement: string; advice: string; facts: Fact[]; problem?: string | null }>()

const back = () => { state.openedWork = null }
/** Escape belongs to whatever is open on top of the page first. */
function onKey(event: KeyboardEvent) {
  if (event.key === 'Escape' && !document.querySelector('dialog[open], [aria-expanded="true"]')) back()
}
// While it goes down, so before the open thing closes itself.
onMounted(() => window.addEventListener('keydown', onKey, true))
onUnmounted(() => window.removeEventListener('keydown', onKey, true))
</script>

<template>
  <button type="button" class="mb-5 flex items-center gap-1.5 text-[13px] font-medium text-accent hover:underline" @click="back"><ChevronLeft :size="15" />{{ tr('All work', 'Semua pekerjaan') }}</button>
  <header>
    <p class="inline-flex h-7 items-center gap-1.5 rounded-full px-3 text-[12.5px] font-semibold" :class="tint"><component :is="icon" :size="13" :stroke-width="2.5" />{{ pill }}</p>
    <h1 class="mt-3.5 text-[26px] leading-tight font-bold tracking-tight break-words wide:text-[30px]">{{ title }}</h1>
    <p class="mt-1 text-[15px] text-dim">{{ subtitle }}</p>
    <p class="mt-7 text-[17px] font-semibold">{{ statement }}</p>
    <p class="mt-1.5 max-w-[760px] text-[14.5px] leading-relaxed text-dim">{{ advice }}</p>
  </header>
  <dl class="mt-7 grid grid-cols-2 gap-x-5 gap-y-[22px] wide:grid-cols-3">
    <div v-for="fact in facts" :key="fact.label" class="min-w-0">
      <dt class="flex items-center gap-2 text-[13px] text-dim"><component :is="fact.icon" :size="14" />{{ fact.label }}</dt>
      <dd class="mt-1.5 text-[14.5px] font-medium break-words select-text">{{ fact.value }}</dd>
    </div>
  </dl>
  <div class="mt-7 flex flex-wrap gap-3"><slot name="buttons" /></div>
  <p v-if="problem" role="alert" class="mt-3 text-[13px] text-amber">{{ problem }}</p>
  <div class="mt-8 space-y-7"><slot /></div>
</template>
