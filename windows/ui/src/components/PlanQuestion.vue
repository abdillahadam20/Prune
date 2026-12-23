<script setup lang="ts">
import { PackageX, Power, Trash2 } from 'lucide-vue-next'
import { computed } from 'vue'
import { appMemory, counted, gigabytes, tr } from '../language'
import { isDisk, total, type PlanItem } from '../state'
import AskDialog from './AskDialog.vue'

const props = defineProps<{ items: PlanItem[] }>()
defineEmits<{ cancel: []; confirm: [] }>()

const groups = computed(() => [
  {
    title: tr('Finished tasks', 'Pekerjaan selesai'), items: props.items.filter((item) => item.work),
    note: tr('The copy and its branch are deleted for good. They do not go to the Recycle Bin.', 'Salinan dan branch-nya dihapus permanen, tidak masuk ke Recycle Bin.'),
  },
  {
    title: tr('Temporary files', 'File sementara'), items: props.items.filter((item) => !item.work && isDisk(item)),
    note: tr('Deleted for good, not to the Recycle Bin. Apps make them again when they need them.', 'Dihapus permanen, tidak masuk ke Recycle Bin. App membuatnya lagi saat butuh.'),
  },
  {
    title: 'Uninstall', items: props.items.filter((item) => item.uninstall),
    note: tr("Each app's own uninstaller opens and asks its questions. Windows may ask for permission. This cannot be undone: to have the app back you install it again. Folders in AppData with exactly its name go to the Recycle Bin.",
      'Uninstaller bawaan tiap app akan terbuka dan bertanya sendiri. Windows bisa meminta izin. Ini tidak bisa dibatalkan: kalau mau app-nya lagi, kamu harus memasangnya ulang. Folder di AppData yang namanya persis sama dipindah ke Recycle Bin.'),
  },
  {
    title: tr('Apps to close', 'App yang ditutup'), items: props.items.filter((item) => item.app),
    note: tr('They close the normal way. An app may ask you to save first.', 'Ditutup dengan cara biasa. App bisa meminta kamu menyimpan dulu.'),
  },
].filter((group) => group.items.length))
const disk = computed(() => props.items.filter(isDisk))
const uninstalls = computed(() => props.items.filter((item) => item.uninstall))
const isDestructive = computed(() => disk.value.length + uninstalls.value.length > 0)
const title = computed(() => {
  const close = props.items.filter((item) => item.app).length
  const steps = [...(disk.value.length ? [tr('delete ', 'hapus ') + gigabytes(total(disk.value))] : []), ...(close ? [tr('close ', 'tutup ') + counted(close, 'app', 'app')] : []),
    ...(uninstalls.value.length ? ['uninstall ' + counted(uninstalls.value.length, 'app', 'app')] : [])]
  const text = steps.length > 1 ? steps.slice(0, -1).join(', ') + tr(' and ', ' dan ') + steps.at(-1) : steps.join('')
  return `${text.charAt(0).toUpperCase()}${text.slice(1)}?`
})
</script>

<template>
  <AskDialog :icon="disk.length ? Trash2 : uninstalls.length ? PackageX : Power" :title="title" :action="disk.length ? tr('Delete now', 'Hapus sekarang') : uninstalls.length ? tr('Uninstall now', 'Uninstall sekarang') : tr('Close apps', 'Tutup app')" :is-destructive="isDestructive" @cancel="$emit('cancel')" @confirm="$emit('confirm')">
    <div class="mt-3.5 max-h-80 space-y-[18px] overflow-y-auto">
      <section v-for="group in groups" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ item.app ? appMemory(item.bytes) : item.bytes || !item.uninstall ? gigabytes(item.bytes) : '?' }}</span></div>
        <p class="mt-2 text-[12.5px]">{{ group.note }}</p>
      </section>
    </div>
  </AskDialog>
</template>
