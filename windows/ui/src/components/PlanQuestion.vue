<script setup lang="ts">
import { Trash2 } from 'lucide-vue-next'
import { computed, onMounted, useTemplateRef } from 'vue'
import { gigabytes, tr } from '../language'
import { total, type PlanItem } from '../state'

const props = defineProps<{ items: PlanItem[] }>()
defineEmits<{ cancel: []; confirm: [] }>()

const dialog = useTemplateRef('dialog')
onMounted(() => dialog.value?.showModal())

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
  <dialog ref="dialog" aria-labelledby="question" class="m-auto w-[400px] rounded-2xl p-[26px] text-[13.5px] text-dim shadow-2xl backdrop:bg-ink/30" @cancel="$emit('cancel')">
    <span class="grid size-11 place-items-center rounded-xl bg-red/11 text-red"><Trash2 :size="20" /></span>
    <h2 id="question" class="mt-4 text-[21px] font-bold text-ink">{{ tr('Delete ', 'Hapus ') + gigabytes(total(items)) }}?</h2>
    <div class="mt-3.5 max-h-80 space-y-[18px] overflow-y-auto">
      <section v-for="group in groups" :key="group.title">
        <h3 class="border-b border-line pb-2 text-[13px] font-semibold text-ink">{{ group.title }}</h3>
        <div v-for="item in group.items" :key="item.id" class="mt-2 flex justify-between gap-3"><span class="truncate text-ink">{{ item.name }}</span><span class="shrink-0 tabular-nums">{{ gigabytes(item.bytes) }}</span></div>
        <p class="mt-2 text-[12.5px]">{{ group.note }}</p>
      </section>
    </div>
    <!-- Cancel comes first, so it has the focus and Return does not delete. -->
    <div class="mt-6 flex gap-2.5 text-sm font-semibold">
      <button class="h-[42px] flex-1 rounded-[10px] bg-selected text-ink" @click="$emit('cancel')">{{ tr('Cancel', 'Batal') }}</button>
      <button class="h-[42px] flex-1 rounded-[10px] bg-red text-white" @click="$emit('confirm')">{{ tr('Delete now', 'Hapus sekarang') }}</button>
    </div>
  </dialog>
</template>
