<script setup lang="ts">
import { ChevronLeft, Container, Hammer, HardDrive, Layers } from 'lucide-vue-next'
import { computed, onMounted } from 'vue'
import type { DockerEntry } from '../api'
import { counted, gigabytes, tr } from '../language'
import { refreshDocker, state, thingItem } from '../state'
import { thingName } from '../wording'
import GroupHeader from './GroupHeader.vue'
import PlanTick from './work/PlanTick.vue'

/** Everything Docker holds. What nothing uses can be picked, one by one. */
onMounted(refreshDocker)

const said = (...words: string[]) => words.filter(Boolean).join(', ')
const lists = computed(() => {
  const docker = state.cleanable?.docker
  if (!docker) return []
  return [
    { title: tr('Volumes', 'Volume'), icon: HardDrive, entries: docker.volumes,
      note: tr('Where containers keep their data, such as a database. A deleted volume cannot be brought back.', 'Tempat container menyimpan data, misalnya database. Volume yang dihapus tidak bisa dikembalikan.'),
      detail: (entry: DockerEntry) => entry.isInUse ? tr('A container uses it. Delete that container first.', 'Dipakai container. Hapus dulu container-nya.') : tr('No container uses it, but it may hold your data', 'Tidak dipakai container, tapi bisa berisi datamu') },
    { title: tr('Containers', 'Container'), icon: Container, entries: docker.containers,
      note: tr('One that is running has to be stopped in Docker first. Deleting a container keeps its volumes.', 'Yang sedang jalan harus dihentikan dulu di Docker. Menghapus container tidak menghapus volume-nya.'),
      detail: (entry: DockerEntry) => entry.detail },
    { title: tr('Images', 'Image'), icon: Layers, entries: docker.images,
      note: tr('What containers are made from. Docker downloads an image again when it is needed.', 'Bahan untuk membuat container. Docker mengunduhnya lagi saat dibutuhkan.'),
      detail: (entry: DockerEntry) => said(entry.detail, entry.isInUse ? tr('used by a container', 'dipakai container') : entry.canGo ? tr('goes with Old Docker images on Clean', 'ikut Image Docker lama di layar Bersihkan') : tr('not used now', 'sedang tidak dipakai')) },
    { title: tr('Build cache', 'Cache build'), icon: Hammer, entries: docker.builds,
      note: tr('Docker cleans this as a whole. Tick Docker build cache on Clean.', 'Docker membersihkannya sekaligus. Centang Cache build Docker di layar Bersihkan.'),
      detail: (entry: DockerEntry) => said(entry.detail, entry.isInUse ? tr('in use', 'sedang dipakai') : entry.canGo ? tr('can go', 'bisa dibersihkan') : tr('shared with an image', 'dipakai bersama image')) },
  ]
})
const nameOf = (entry: DockerEntry) => entry.thing ? thingName(entry.thing) : entry.name || tr('Without a name', 'Tanpa nama')
const sum = (entries: DockerEntry[]) => entries.reduce((all, { bytes }) => all + (bytes ?? 0), 0)
/** A build cache can hold thousands. */
const SHOWN = 100
</script>

<template>
  <button type="button" class="mb-6 flex items-center gap-1.5 text-sm text-dim" @click="state.opensDocker = false"><ChevronLeft :size="15" />{{ tr('Clean', 'Bersihkan') }}</button>
  <h1 class="text-3xl font-bold">Docker</h1>
  <p class="mt-3 text-[15px] text-dim">{{ tr('Tick what may go. It joins the plan below, and you confirm it there. What is in use cannot be ticked.', 'Centang yang boleh dihapus. Pilihanmu masuk ke rencana di bawah, dan kamu konfirmasi lagi di sana. Yang sedang dipakai tidak bisa dicentang.') }}</p>
  <p v-if="state.dockerFailed" role="alert" class="mt-6 text-amber">{{ tr('This could not be read. Try again.', 'Isinya tidak bisa dibaca. Coba lagi.') }}</p>
  <p v-if="!lists.length" class="mt-8 text-dim">{{ tr('Docker is not running', 'Docker sedang tidak jalan') }}</p>
  <section v-for="list in lists" :key="list.title" class="mt-8">
    <GroupHeader :title="list.title" :remark="`${counted(list.entries.length, 'item', 'item')}, ${gigabytes(sum(list.entries))}`" :note="list.note" can-refresh :is-refreshing="state.isReadingDocker" @refresh="refreshDocker" />
    <p v-if="!list.entries.length" class="py-3.5 text-sm text-dim">{{ tr('Nothing here', 'Kosong') }}</p>
    <div v-for="(entry, index) in list.entries.slice(0, SHOWN)" :key="index" class="flex items-center gap-3.5 border-b border-line py-2.5">
      <PlanTick v-if="entry.thing" :item="thingItem(entry.thing)" :name="nameOf(entry)" /><span v-else class="w-[18px] shrink-0" />
      <span class="grid size-8 shrink-0 place-items-center rounded-lg" :class="entry.thing ? 'bg-blue/12 text-blue' : 'bg-rail text-faint'"><component :is="list.icon" :size="15" /></span>
      <div class="min-w-0 flex-1"><p class="truncate text-[14.5px] font-medium" :class="{ 'text-dim': !entry.thing }" :title="entry.name">{{ nameOf(entry) }}</p><p v-if="list.detail(entry)" class="truncate text-[12.5px] text-dim">{{ list.detail(entry) }}</p></div>
      <span class="shrink-0 text-[14.5px] tabular-nums">{{ entry.bytes === null ? '?' : gigabytes(entry.bytes) }}</span>
    </div>
    <p v-if="list.entries.length > SHOWN" class="mt-3 text-[13px] text-dim">{{ tr(`and ${list.entries.length - SHOWN} smaller ones`, `dan ${list.entries.length - SHOWN} lagi yang lebih kecil`) }}</p>
  </section>
</template>
