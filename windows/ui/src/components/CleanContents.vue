<script setup lang="ts">
import { ChevronLeft, FolderOpen, LoaderCircle } from 'lucide-vue-next'
import { onMounted, ref } from 'vue'
import { readCache, showCache, type CacheEntry } from '../api'
import { counted, gigabytes, tr } from '../language'
import { state, type PlanItem } from '../state'
import GroupHeader from './GroupHeader.vue'

/** What is inside a cache on the Clean screen. Only to look at: part of a cache cannot be missed on its own. */
const props = defineProps<{ item: PlanItem }>()
const entries = ref<CacheEntry[]>([])
const isRead = ref(false)
const failed = ref(false)

onMounted(async () => {
  try { entries.value = await readCache(props.item.id) } catch { failed.value = true }
  isRead.value = true
})
/** A cache can hold thousands. */
const SHOWN = 100
</script>

<template>
  <button type="button" class="mb-6 flex items-center gap-1.5 text-sm text-dim" @click="state.openedClean = null"><ChevronLeft :size="15" />{{ tr('Clean', 'Bersihkan') }}</button>
  <h1 class="text-3xl font-bold">{{ item.name }}</h1>
  <p class="mt-3 text-[15px] text-dim">{{ gigabytes(item.bytes) }}, {{ item.path }}. {{ tr('It is made again when needed.', 'Dibuat lagi saat dibutuhkan.') }}</p>
  <button type="button" class="mt-4 flex h-[38px] items-center gap-2 rounded-lg border border-line bg-solid px-3.5 text-[13.5px] font-medium" @click="showCache(item.id).catch(() => { failed = true })"><FolderOpen :size="15" />{{ tr('Show in File Explorer', 'Tampilkan di File Explorer') }}</button>
  <p v-if="failed" class="mt-6 text-amber">{{ tr('This could not be read. Try again.', 'Isinya tidak bisa dibaca. Coba lagi.') }}</p>
  <p v-if="!isRead" class="mt-8 flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}</p>
  <section v-else-if="!failed" class="mt-8">
    <GroupHeader :title="tr('Inside', 'Isinya')" :remark="`${counted(entries.length, 'item', 'item')}, ${gigabytes(entries.reduce((all, { bytes }) => all + bytes, 0))}`" />
    <p v-if="!entries.length" class="py-3.5 text-sm text-dim">{{ tr('Nothing here', 'Kosong') }}</p>
    <div v-for="(entry, index) in entries.slice(0, SHOWN)" :key="index" class="flex items-center gap-3.5 border-b border-line py-2.5">
      <p class="min-w-0 flex-1 truncate text-[14.5px] font-medium" :title="entry.name">{{ entry.name }}</p><span class="shrink-0 text-[14.5px] tabular-nums">{{ gigabytes(entry.bytes) }}</span>
    </div>
    <p v-if="entries.length > SHOWN" class="mt-3 text-[13px] text-dim">{{ tr(`and ${entries.length - SHOWN} smaller ones`, `dan ${entries.length - SHOWN} lagi yang lebih kecil`) }}</p>
  </section>
</template>
