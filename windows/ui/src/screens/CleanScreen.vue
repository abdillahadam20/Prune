<script setup lang="ts">
import { AppWindow, Check, ChevronRight, Code, Container, Folder, LoaderCircle, Lock, Trash2 } from 'lucide-vue-next'
import { computed, watch } from 'vue'
import { color } from '../colors'
import CleanContents from '../components/CleanContents.vue'
import DockerPage from '../components/DockerPage.vue'
import GroupHeader from '../components/GroupHeader.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import { counted, gigabytes, tr } from '../language'
import { cleanItems, isDocker, isPlanned, openItem, state, thingItems, toggle, total, type CleanPart, type PlanItem } from '../state'
import { subtitle } from '../wording'

const part = computed({ get: () => state.cleanPart, set: (part) => { state.cleanPart = part } })
const opened = computed(() => cleanItems.value.find((item) => item.id === state.openedClean))

const title = computed(() => {
  if (!state.cleanable) return tr('Clean', 'Bersihkan')
  const size = gigabytes(total(cleanItems.value))
  return cleanItems.value.length ? tr(`${size} can be freed`, `${size} bisa dibebaskan`) : tr('All clean', 'Sudah bersih')
})
const hint = computed(() => cleanItems.value.length
  ? tr('Everything here is safe to delete. Untick what you want to keep, then click Clean at the bottom right.', 'Semua di sini aman dihapus. Hapus centang yang mau kamu simpan, lalu klik Bersihkan di kanan bawah.')
  : tr('Only things that are safe to delete show up here.', 'Hanya yang aman dihapus yang muncul di sini.'))
const tasks = computed(() => cleanItems.value.filter((item) => item.work))
const caches = computed(() => cleanItems.value.filter((item) => !item.work))
const developer = computed(() => caches.value.filter((item) => item.isTool))
const apps = computed(() => caches.value.filter((item) => !item.isTool))

const cards = computed(() => [
  { id: 'all' as CleanPart, icon: Trash2, title: tr('All', 'Semua'), note: tr('safe to delete', 'aman dihapus'), items: cleanItems.value },
  { id: 'finished' as CleanPart, icon: Check, title: tr('Finished tasks', 'Pekerjaan selesai'), note: tr('copies of merged work', 'salinan yang sudah digabung'), items: tasks.value },
  { id: 'developer' as CleanPart, icon: Code, title: tr('Developer caches', 'Cache developer'), note: [...new Set(developer.value.map((item) => isDocker(item) ? 'Docker' : item.name))].join(', ') || 'npm, pnpm, Gradle', items: developer.value },
  { id: 'apps' as CleanPart, icon: AppWindow, title: tr('App caches', 'Cache app'), note: tr('browsers, apps, Temp', 'browser, app, Temp'), items: apps.value },
].map(({ items, ...card }) => ({ ...card, value: gigabytes(total(items)), isEnabled: items.length > 0 })))
// A part that was just cleaned has nothing left to show.
watch(cards, (now) => { if (!now.find((card) => card.id === part.value)?.isEnabled) part.value = 'all' })

const lists = computed(() => [
  {
    title: tr('Temporary files', 'File sementara'), remark: tr('apps make them again when needed', 'app membuatnya lagi saat butuh'), empty: tr('No temporary files can be deleted right now.', 'Tidak ada file sementara yang bisa dihapus sekarang.'),
    items: part.value === 'all' ? caches.value : part.value === 'developer' ? developer.value : part.value === 'apps' ? apps.value : [],
  },
  {
    title: tr('Finished tasks', 'Pekerjaan selesai'), remark: tasks.value.length ? `${counted(tasks.value.length, 'task', 'pekerjaan')}, ${gigabytes(total(tasks.value))}` : '', empty: tr('No task is safe to delete yet.', 'Belum ada pekerjaan yang aman dihapus.'),
    items: part.value === 'all' || part.value === 'finished' ? tasks.value : [],
  },
].filter((list) => list.items.length || part.value === 'all'))
const docker = computed(() => part.value === 'all' || part.value === 'developer' ? state.cleanable?.docker : null)
const pickedThings = computed(() => thingItems.value.filter(isPlanned).length)
const biggest = computed(() => Math.max(...caches.value.map((item) => item.bytes), 1))
const look = (item: PlanItem) => item.work ? { icon: Check, tint: 'text-green bg-green/12', bar: '' } : item.isTool ? { icon: Folder, tint: 'text-blue bg-blue/12', bar: 'bg-blue' } : { icon: Folder, tint: 'text-amber bg-amber/12', bar: 'bg-amber' }

const dockerDetail = (item: PlanItem) => item.startsTicked === false
  ? tr('Images without a name that no container uses', 'Image tanpa nama yang tidak dipakai container mana pun')
  : tr('Steps Docker kept from earlier builds', 'Langkah yang disimpan Docker dari build sebelumnya')

const panel = computed(() => {
  const usage = state.reading?.usage
  if (!usage) return null
  // What Docker frees may stay inside its own disk file.
  const freeing = total(cleanItems.value.filter((item) => isPlanned(item) && !isDocker(item)))
  const free = usage.diskFree + freeing
  const lines = [
    { name: tr('Developer caches', 'Cache developer'), color: color('blue'), bytes: total(developer.value.filter((item) => isPlanned(item) && !isDocker(item))) },
    { name: tr('App caches', 'Cache app'), color: color('amber'), bytes: total(apps.value.filter(isPlanned)) },
    { name: tr('Finished tasks', 'Pekerjaan selesai'), color: color('green'), bytes: total(tasks.value.filter(isPlanned)) },
    { name: tr('Inside Docker', 'Di dalam Docker'), color: color('track'), bytes: total(developer.value.filter((item) => isPlanned(item) && isDocker(item))) },
  ]
  return {
    headline: `${freeing ? '± ' : ''}${gigabytes(free)} ${tr('free', 'kosong')}`,
    caption: tr(`now ${gigabytes(usage.diskFree)} of ${gigabytes(usage.diskTotal)}`, `sekarang ${gigabytes(usage.diskFree)} dari ${gigabytes(usage.diskTotal)}`) + (freeing ? tr('. Files in use are kept, so it can be a little less.', '. File yang sedang dipakai dilewati, jadi bisa sedikit kurang.') : ''),
    bar: [{ share: Math.max(usage.diskTotal - free, 0), color: color('ink') }, { share: freeing, color: color('green') }, { share: usage.diskFree, color: color('track') }],
    lines: lines.filter((line) => line.bytes).map((line) => ({ ...line, value: gigabytes(line.bytes) })),
  }
})
</script>

<template>
  <DockerPage v-if="state.opensDocker" />
  <CleanContents v-else-if="opened" :key="opened.id" :item="opened" />
  <template v-else>
  <ScreenHeader :title="title" :subtitle="hint" />
  <p v-if="state.scanFailed" class="text-amber">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</p>
  <p v-else-if="!state.cleanable" class="flex items-center gap-2.5 text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}</p>
  <template v-else>
    <ToolCards v-model="part" :cards="cards" class="mb-6" />
    <SplitView>
      <fieldset :disabled="state.isRunningPlan">
        <section v-for="list in lists" :key="list.title" class="mb-8">
          <GroupHeader :title="list.title" :remark="list.remark" />
          <p v-if="!list.items.length" class="border-b border-line py-4 text-sm text-dim">{{ list.empty }}</p>
          <div v-for="item in list.items" :key="item.id" class="flex items-center gap-1.5 border-b border-line">
          <label :title="item.path" class="flex min-w-0 flex-1 cursor-pointer items-center gap-3.5 py-2.5">
            <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :checked="isPlanned(item)" @change="toggle(item)" />
            <span class="grid size-8 shrink-0 place-items-center rounded-lg" :class="look(item).tint"><component :is="look(item).icon" :size="16" :stroke-width="2.25" /></span>
            <span class="min-w-0 flex-1"><span class="block truncate text-[15px] font-medium">{{ item.name }}</span>
              <span class="block truncate text-[12.5px] text-dim">{{ item.work ? subtitle(item.work) : item.path || dockerDetail(item) }}</span></span>
            <span class="hidden shrink-0 truncate text-[13px] text-dim wide:block" :class="item.work ? 'w-[230px]' : 'w-[150px]'">{{ item.work ? tr('Deletes the copy and its branch', 'Salinan dan branch-nya dihapus') : item.startsTicked === false ? tr('Not used now', 'Sedang tidak dipakai') : tr('Rebuilt automatically', 'Dibuat ulang otomatis') }}</span>
            <span v-if="!item.work" class="hidden h-1.5 w-[70px] shrink-0 overflow-hidden rounded-full bg-track wide:block"><i class="block h-full min-w-0.5 rounded-full" :class="look(item).bar" :style="{ width: `${item.bytes / biggest * 100}%` }" /></span>
            <span class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums">{{ gigabytes(item.bytes) }}</span>
          </label>
          <button type="button" class="grid h-9 w-8 shrink-0 place-items-center rounded-lg text-dim hover:bg-selected" :title="tr('See inside', 'Lihat isinya')" :aria-label="tr(`See inside ${item.name}`, `Lihat isi ${item.name}`)" @click="openItem(item)"><ChevronRight :size="16" /></button>
          </div>
        </section>
        <section v-if="docker" class="mb-8">
          <GroupHeader title="Docker" :remark="tr('you choose, nothing is ticked for you', 'kamu yang pilih, tidak ada yang dicentang otomatis')" />
          <button type="button" class="flex w-full items-center gap-3.5 border-b border-line py-2.5 text-left hover:bg-rail" @click="state.opensDocker = true">
            <span class="grid size-8 shrink-0 place-items-center rounded-lg bg-blue/12 text-blue"><Container :size="16" :stroke-width="2.25" /></span>
            <span class="min-w-0 flex-1"><span class="block truncate text-[15px] font-medium">{{ tr('Containers, volumes and images', 'Container, volume, dan image') }}</span>
              <span class="block truncate text-[12.5px] text-dim">{{ [counted(docker.containers.length, 'container', 'container'), counted(docker.volumes.length, 'volume', 'volume'), counted(docker.images.length, 'image', 'image')].join(', ') }}</span></span>
            <span class="shrink-0 text-[13px] text-dim">{{ pickedThings ? tr(`${pickedThings} picked`, `${pickedThings} dipilih`) : tr('Choose what to delete', 'Pilih yang mau dihapus') }}</span>
            <span class="grid w-8 shrink-0 place-items-center text-dim"><ChevronRight :size="16" /></span>
          </button>
        </section>
        <div class="flex gap-3 rounded-lg bg-rail p-4 text-[13px] text-dim">
          <Lock :size="14" class="mt-0.5 shrink-0" />
          <div class="space-y-1.5">
            <p>{{ tr('Tasks that are in use, have uncommitted files, or hold local files such as .env never show up here.', 'Pekerjaan yang sedang dipakai, punya file yang belum di-commit, atau punya file lokal seperti .env tidak pernah muncul di sini.') }}</p>
            <p>{{ tr('Temporary files of open apps are skipped. Quit an app to include its files.', 'File sementara milik app yang sedang terbuka dilewati. Tutup app-nya kalau mau ikut dibersihkan.') }}</p>
          </div>
        </div>
      </fieldset>
      <template #panel>
        <SidePanel v-if="panel" :title="tr('Disk after cleaning', 'Disk setelah dibersihkan')" v-bind="panel" :note="tr('Your documents, photos, passwords and app settings are not touched.', 'Dokumen, foto, password, dan pengaturan app tidak disentuh.')" />
      </template>
    </SplitView>
  </template>
  </template>
</template>
