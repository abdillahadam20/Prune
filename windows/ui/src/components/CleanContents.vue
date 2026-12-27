<script setup lang="ts">
import { ChevronLeft, FolderOpen, LoaderCircle } from 'lucide-vue-next'
import { computed, onMounted, ref } from 'vue'
import { readCache, readDocker, showCache, type CacheEntry, type DockerContents, type DockerEntry } from '../api'
import { counted, gigabytes, tr } from '../language'
import { isDocker, state, type PlanItem } from '../state'
import GroupHeader from './GroupHeader.vue'

/** What is inside a row of the Clean screen. Only to look at: part of a cache cannot be missed on its own. */
const props = defineProps<{ item: PlanItem }>()
const entries = ref<CacheEntry[]>([])
const docker = ref<DockerContents | null>(null)
const isRead = ref(false)
const failed = ref(false)

onMounted(async () => {
  try {
    if (isDocker(props.item)) docker.value = await readDocker()
    else entries.value = await readCache(props.item.id)
  } catch { failed.value = true }
  isRead.value = true
})

const row = (entry: DockerEntry, name: string, remark: string) => ({ name, bytes: entry.bytes, detail: [entry.detail, remark].filter(Boolean).join(', ') })
const inUse = () => tr('used by a container', 'dipakai container')
const canGo = () => tr('can go', 'bisa dibersihkan')
const lists = computed(() => {
  if (!isDocker(props.item)) return [{ title: tr('Inside', 'Isinya'), rows: entries.value.map((entry) => ({ ...entry, detail: '' })) }]
  if (!docker.value) return []
  const { builds, images, containers, volumes } = docker.value
  return [
    { title: tr('Build cache', 'Cache build'), rows: builds.map((entry) => row(entry, entry.name, entry.isInUse ? tr('in use', 'sedang dipakai') : entry.canGo ? canGo() : tr('shared with an image', 'dipakai bersama image'))) },
    { title: tr('Images', 'Image'), rows: images.map((entry) => row(entry, entry.name || tr('Without a name', 'Tanpa nama'), entry.isInUse ? inUse() : entry.canGo ? canGo() : tr('not used now', 'sedang tidak dipakai'))) },
    { title: tr('Containers', 'Container'), rows: containers.map((entry) => row(entry, entry.name, '')) },
    { title: tr('Volumes', 'Volume'), rows: volumes.map((entry) => row(entry, entry.name, entry.isInUse ? inUse() : tr('no container uses it, but it may hold your data', 'tidak dipakai container, tapi bisa berisi datamu'))) },
  ]
})
const sum = (rows: { bytes: number | null }[]) => rows.reduce((all, { bytes }) => all + (bytes ?? 0), 0)
/** A cache can hold thousands. */
const SHOWN = 100
</script>

<template>
  <button type="button" class="mb-6 flex items-center gap-1.5 text-sm text-dim" @click="state.openedClean = null"><ChevronLeft :size="15" />{{ tr('Clean', 'Bersihkan') }}</button>
  <h1 class="text-3xl font-bold">{{ isDocker(item) ? 'Docker' : item.name }}</h1>
  <p class="mt-3 text-[15px] text-dim">{{ isDocker(item)
    ? tr('Clean only takes the build cache and images without a name. The rest is here to look at.', 'Yang dibersihkan hanya cache build dan image tanpa nama. Sisanya hanya untuk dilihat.')
    : `${gigabytes(item.bytes)}, ${item.path}. ${tr('It is made again when needed.', 'Dibuat lagi saat dibutuhkan.')}` }}</p>
  <button v-if="!isDocker(item)" type="button" class="mt-4 flex h-[38px] items-center gap-2 rounded-lg border border-line bg-solid px-3.5 text-[13.5px] font-medium" @click="showCache(item.id).catch(() => { failed = true })"><FolderOpen :size="15" />{{ tr('Show in File Explorer', 'Tampilkan di File Explorer') }}</button>
  <p v-if="failed" class="mt-6 text-amber">{{ tr('This could not be read. Try again.', 'Isinya tidak bisa dibaca. Coba lagi.') }}</p>
  <p v-if="!isRead" class="mt-8 flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}</p>
  <p v-else-if="!lists.length && !failed" class="mt-8 text-dim">{{ tr('Docker is not running', 'Docker sedang tidak jalan') }}</p>
  <template v-else-if="!failed">
    <section v-for="list in lists" :key="list.title" class="mt-8">
      <GroupHeader :title="list.title" :remark="`${counted(list.rows.length, 'item', 'item')}, ${gigabytes(sum(list.rows))}`" />
      <p v-if="!list.rows.length" class="py-3.5 text-sm text-dim">{{ tr('Nothing here', 'Kosong') }}</p>
      <div v-for="(line, index) in list.rows.slice(0, SHOWN)" :key="index" class="flex items-center gap-3.5 border-b border-line py-2.5">
        <div class="min-w-0 flex-1"><p class="truncate text-[14.5px] font-medium" :title="line.name">{{ line.name }}</p><p v-if="line.detail" class="truncate text-[12.5px] text-dim">{{ line.detail }}</p></div>
        <span class="shrink-0 text-[14.5px] tabular-nums">{{ line.bytes === null ? '?' : gigabytes(line.bytes) }}</span>
      </div>
      <p v-if="list.rows.length > SHOWN" class="mt-3 text-[13px] text-dim">{{ tr(`and ${list.rows.length - SHOWN} smaller ones`, `dan ${list.rows.length - SHOWN} lagi yang lebih kecil`) }}</p>
    </section>
  </template>
</template>
