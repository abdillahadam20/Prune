<script setup lang="ts">
import { ChevronRight, EyeOff, File, Folder, LoaderCircle } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import type { DiskPart } from '../../api'
import { gigabytes, tr } from '../../language'

const props = defineProps<{ parts: DiskPart[] | null; isReadable: boolean; isLoading: boolean; failed: boolean }>()
const emit = defineEmits<{ open: [name: string] }>()

const showsAll = ref(false)
const shown = 30
const list = computed(() => props.parts ?? [])
</script>

<template>
  <div>
    <h2 class="flex justify-between border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">
      {{ tr('What is inside', 'Isinya') }}
      <span v-if="parts" class="text-[13px] font-normal text-dim">{{ parts.length }}</span>
    </h2>
    <p v-if="failed" class="border-b border-line py-4 text-sm text-amber">
      {{ tr('The folder could not be read. Try again.', 'Folder ini tidak bisa dibaca. Coba lagi.') }}
    </p>
    <p v-else-if="isLoading || !parts" class="flex items-center gap-2.5 border-b border-line py-4 text-sm text-dim">
      <LoaderCircle :size="15" class="animate-spin" />{{ tr('Measuring sizes…', 'Menghitung ukuran…') }}
    </p>
    <p v-else-if="!isReadable" class="border-b border-line py-4 text-sm text-dim">
      {{ tr('Windows does not let Prune read this folder, so what is in it is unknown.', 'Windows tidak mengizinkan Prune membacanya, jadi isinya tidak diketahui.') }}
    </p>
    <p v-else-if="!list.length" class="border-b border-line py-4 text-sm text-dim">
      {{ tr('This folder is empty, or it only holds files that are in the cloud.', 'Folder ini kosong, atau isinya hanya file yang ada di cloud.') }}
    </p>
    <template v-for="part in showsAll ? list : list.slice(0, shown)" :key="part.name">
      <button v-if="part.isFolder" class="flex w-full items-center gap-3 border-b border-line py-2.5 text-left hover:bg-rail" @click="emit('open', part.name)">
        <Folder :size="15" :stroke-width="2" class="shrink-0 text-faint" />
        <span class="min-w-0 flex-1 truncate text-[13.5px]">{{ part.name }}</span>
        <span v-if="part.isReadable" class="shrink-0 text-[13.5px] tabular-nums text-dim">{{ gigabytes(part.bytes) }}</span>
        <span v-else class="flex shrink-0 items-center gap-1 text-[12.5px] text-dim" :title="tr('Windows does not let Prune read it', 'Windows tidak mengizinkan Prune membacanya')">
          <EyeOff :size="13" />{{ tr('Hidden', 'Tersembunyi') }}
        </span>
        <ChevronRight :size="13" class="shrink-0 text-faint" />
      </button>
      <div v-else class="flex items-center gap-3 border-b border-line py-2.5">
        <File :size="15" :stroke-width="2" class="shrink-0 text-faint" />
        <span class="min-w-0 flex-1 truncate text-[13.5px]">{{ part.name }}</span>
        <span class="shrink-0 text-[13.5px] tabular-nums text-dim">{{ gigabytes(part.bytes) }}</span>
        <span class="w-[13px] shrink-0" />
      </div>
    </template>
    <button v-if="list.length > shown && !showsAll" class="mt-3.5 text-[14px] font-semibold text-accent hover:underline" @click="showsAll = true">
      {{ tr(`Show ${list.length - shown} more`, `Tampilkan ${list.length - shown} lagi`) }}
    </button>
  </div>
</template>
