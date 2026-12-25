<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, onMounted, reactive, ref, useTemplateRef, watch } from 'vue'
import { tr } from '../language'
import { showTour, stops, tour } from '../tour'

/** Points at one part of the window at a time. A dialog, so the rest waits and Escape ends it. */
const dialog = useTemplateRef('dialog')
const card = useTemplateRef('card')
const stop = computed(() => stops[tour.value ?? 0]!)
const isLast = computed(() => tour.value === stops.length - 1)
const hole = ref<{ left: number; top: number; width: number; height: number } | null>(null)
const place = reactive({ left: 0, top: 0 })

async function measure() {
  await nextTick()
  const found = document.querySelector(`[data-tour="${stop.value.id}"]`)?.getBoundingClientRect()
  const [width, height] = [card.value?.offsetWidth ?? 360, card.value?.offsetHeight ?? 190]
  // Without its target, such as while a number is still being read, the words stand in the middle.
  hole.value = found ? { left: found.left - 8, top: found.top - 8, width: found.width + 16, height: found.height + 16 } : null
  if (!hole.value) { Object.assign(place, { left: (innerWidth - width) / 2, top: (innerHeight - height) / 2 }); return }
  const { left, top, width: wide, height: tall } = hole.value
  const below = top + tall + 14
  Object.assign(place, { left: Math.min(Math.max(left + wide / 2 - width / 2, 16), innerWidth - width - 16), top: below + height + 16 <= innerHeight ? below : Math.max(top - height - 14, 16) })
}
watch(tour, measure)
onMounted(() => { dialog.value?.showModal(); void measure(); window.addEventListener('resize', measure) })
onBeforeUnmount(() => window.removeEventListener('resize', measure))
</script>

<template>
  <dialog ref="dialog" aria-labelledby="tour-title" class="fixed inset-0 m-0 size-full max-h-none max-w-none overflow-hidden bg-transparent backdrop:bg-transparent" @cancel.prevent="showTour(null)">
    <i aria-hidden="true" class="absolute rounded-2xl shadow-[0_0_0_9999px_rgb(0_0_0/0.5)] transition-all duration-200 motion-reduce:transition-none" :style="hole ? { left: `${hole.left}px`, top: `${hole.top}px`, width: `${hole.width}px`, height: `${hole.height}px` } : { left: '50%', top: '50%' }" />
    <section ref="card" class="absolute w-[360px] rounded-2xl bg-surface p-5 text-ink shadow-2xl transition-all duration-200 motion-reduce:transition-none" :style="{ left: `${place.left}px`, top: `${place.top}px` }">
      <h2 id="tour-title" class="text-lg font-bold">{{ stop.title() }}</h2>
      <p aria-live="polite" class="mt-1.5 text-[13.5px] leading-relaxed text-dim">{{ stop.text() }}</p>
      <div class="mt-5 flex items-center gap-2 text-[13px]">
        <span role="img" :aria-label="tr(`Step ${(tour ?? 0) + 1} of ${stops.length}`, `Langkah ${(tour ?? 0) + 1} dari ${stops.length}`)" class="mr-auto flex gap-[5px]"><i v-for="(_, index) in stops" :key="index" class="h-1.5 rounded-full" :class="index === tour ? 'w-4 bg-accent' : 'w-1.5 bg-track'" /></span>
        <button v-if="tour" type="button" class="h-8 rounded-lg border border-line px-3 font-medium hover:bg-rail" @click="showTour(tour - 1)">{{ tr('Back', 'Kembali') }}</button>
        <button v-if="!isLast" type="button" class="h-8 rounded-lg border border-line px-3 font-medium hover:bg-rail" @click="showTour(null)">{{ tr('Skip', 'Lewati') }}</button>
        <button type="button" autofocus class="h-8 rounded-lg bg-brand px-4 font-semibold text-white" @click="showTour((tour ?? 0) + 1)">{{ isLast ? tr('Done', 'Selesai') : tr('Next', 'Lanjut') }}</button>
      </div>
    </section>
  </dialog>
</template>
