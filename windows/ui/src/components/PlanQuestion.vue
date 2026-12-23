<script setup lang="ts">
import { Trash2 } from 'lucide-vue-next'
import { computed } from 'vue'
import { gigabytes, tr } from '../language'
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
    title: tr('Temporary files', 'File sementara'), items: props.items.filter((item) => !item.work),
    note: tr('Deleted for good, not to the Recycle Bin. Apps make them again when they need them.', 'Dihapus permanen, tidak masuk ke Recycle Bin. App membuatnya lagi saat butuh.'),
  },
].filter((group) => group.items.length))
</script>

<template>
  <AskDialog :icon="Trash2" :title="tr('Delete ', 'Hapus ') + gigabytes(total(items)) + '?'" :action="tr('Delete now', 'Hapus sekarang')" is-destructive @cancel="$emit('cancel')" @confirm="$emit('confirm')">
    <div class="mt-3.5 max-h-80 space-y-[18px] overflow-y-auto">
      <section v-for="group in groups" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ gigabytes(item.bytes) }}</span></div>
        <p class="mt-2 text-[12.5px]">{{ group.note }}</p>
      </section>
    </div>
  </AskDialog>
</template>
