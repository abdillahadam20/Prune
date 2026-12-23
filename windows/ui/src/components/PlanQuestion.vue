<script setup lang="ts">
import { Power, Trash2 } from 'lucide-vue-next'
import { computed } from 'vue'
import { appMemory, counted, gigabytes, tr } from '../language'
import { total, type PlanItem } from '../state'
import AskDialog from './AskDialog.vue'

const props = defineProps<{ items: PlanItem[] }>()
defineEmits<{ cancel: []; confirm: [] }>()

const groups = computed(() => [
  {
    title: tr('Finished tasks', 'Pekerjaan selesai'), items: props.items.filter((item) => item.work),
    note: tr('The copy and its branch are deleted for good. They do not go to the Recycle Bin.', 'Salinan dan branch-nya dihapus permanen, tidak masuk ke Recycle Bin.'),
  },
  {
    title: tr('Temporary files', 'File sementara'), items: props.items.filter((item) => !item.work && !item.app),
    note: tr('Deleted for good, not to the Recycle Bin. Apps make them again when they need them.', 'Dihapus permanen, tidak masuk ke Recycle Bin. App membuatnya lagi saat butuh.'),
  },
  {
    title: tr('Apps to close', 'App yang ditutup'), items: props.items.filter((item) => item.app),
    note: tr('They close the normal way. An app may ask you to save first.', 'Ditutup dengan cara biasa. App bisa meminta kamu menyimpan dulu.'),
  },
].filter((group) => group.items.length))
const disk = computed(() => props.items.filter((item) => !item.app))
const title = computed(() => {
  const close = props.items.length - disk.value.length
  const steps = [...(disk.value.length ? [tr('delete ', 'hapus ') + gigabytes(total(disk.value))] : []), ...(close ? [tr('close ', 'tutup ') + counted(close, 'app', 'app')] : [])]
  const text = steps.join(tr(' and ', ' dan '))
  return `${text.charAt(0).toUpperCase()}${text.slice(1)}?`
})
</script>

<template>
  <AskDialog :icon="disk.length ? Trash2 : Power" :title="title" :action="disk.length ? tr('Delete now', 'Hapus sekarang') : tr('Close apps', 'Tutup app')" :is-destructive="disk.length > 0" @cancel="$emit('cancel')" @confirm="$emit('confirm')">
    <div class="mt-3.5 max-h-80 space-y-[18px] overflow-y-auto">
      <section v-for="group in groups" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ item.app ? appMemory(item.bytes) : gigabytes(item.bytes) }}</span></div>
        <p class="mt-2 text-[12.5px]">{{ group.note }}</p>
      </section>
    </div>
  </AskDialog>
</template>
