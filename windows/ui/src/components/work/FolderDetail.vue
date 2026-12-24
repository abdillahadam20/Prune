<script setup lang="ts">
import { Check, Clock, FileSearch, Files, Folder, FolderOpen, HardDrive, Undo2 } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { openWorkIn, type FolderWork } from '../../api'
import { nameOf, progress, progresses, setFinished, subtitleOf } from '../../folders'
import { ago, counted, gigabytes, tr } from '../../language'
import { folderItems } from '../../state'
import ActionButton from './ActionButton.vue'
import DetailList from './DetailList.vue'
import DetailPage from './DetailPage.vue'
import PlanButton from './PlanButton.vue'

const props = defineProps<{ folder: FolderWork }>()
const now = computed(() => progress(props.folder))
const isFinished = computed(() => now.value === 'finished')
const planItem = computed(() => folderItems.value.find((item) => item.path === props.folder.path))
const problem = ref<string | null>(null)

const statement = computed(() => !props.folder.files.length ? tr('No file changed in the last 30 days.', 'Tidak ada file yang berubah dalam 30 hari terakhir.') : counted(props.folder.files.length, 'file', 'file') + tr(' changed in the last 30 days.', ' berubah dalam 30 hari terakhir.'))
const advice = computed(() => isFinished.value
  ? tr('You marked it as finished. If a file changes, it goes back to in progress. Prune never ticks it for you: add it to the plan if it may go.', 'Kamu sudah menandainya selesai. Kalau ada file yang berubah, statusnya kembali ke sedang dikerjakan. Prune tidak pernah mencentangnya sendiri: masukkan ke rencana kalau boleh dihapus.')
  : tr('Only you know when this is finished, so Prune never ticks it for you. In the plan you choose the Recycle Bin or deleting for good.', 'Hanya kamu yang tahu kapan ini selesai, jadi Prune tidak pernah mencentangnya sendiri. Di rencana, kamu pilih ke Recycle Bin atau hapus permanen.'))
const facts = computed(() => [
  { icon: Folder, label: 'Folder', value: props.folder.path },
  { icon: HardDrive, label: tr('Size', 'Ukuran'), value: gigabytes(props.folder.bytes) },
  { icon: Clock, label: tr('Last change', 'Terakhir berubah'), value: ago(props.folder.latest.changedAt) },
])
const lines = computed(() => (props.folder.files.length ? props.folder.files : [props.folder.latest]).map((file) => ({ text: file.path, note: ago(file.changedAt) })))

async function open(target: 'folder' | 'newestFile') {
  problem.value = await openWorkIn(props.folder.path, target).then(() => null, () => tr('It could not be opened. It may have been moved since the scan.', 'Tidak bisa dibuka. Mungkin sudah dipindah sejak dipindai.'))
}
</script>

<template>
  <DetailPage :pill="progresses[now].title()" :icon="isFinished ? Check : folder.isLoose ? Files : Folder" :tint="progresses[now].tint" :title="nameOf(folder)" :subtitle="subtitleOf(folder)" :statement="statement" :advice="advice" :facts="facts" :problem="problem">
    <template #buttons>
      <ActionButton :icon="FolderOpen" @click="open('folder')">{{ tr('Show in File Explorer', 'Tampilkan di File Explorer') }}</ActionButton>
      <ActionButton :icon="FileSearch" @click="open('newestFile')">{{ tr('Show latest file', 'Tampilkan file terakhir') }}</ActionButton>
      <ActionButton :icon="isFinished ? Undo2 : Check" :is-main="!isFinished" @click="setFinished(folder, !isFinished)">{{ isFinished ? tr('Not finished', 'Belum selesai') : tr('Mark as finished', 'Tandai selesai') }}</ActionButton>
      <PlanButton v-if="planItem" :item="planItem" />
    </template>
    <DetailList :title="folder.files.length ? tr('Changed recently', 'Baru berubah') : tr('Last changed file', 'File yang terakhir berubah')" :lines="lines" />
  </DetailPage>
</template>
