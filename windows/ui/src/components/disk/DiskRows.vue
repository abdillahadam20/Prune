<script setup lang="ts">
import { ChevronRight, EyeOff } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import type { DiskFolder } from '../../api'
import { color } from '../../colors'
import { folderBytes, groupOf, groups, name } from '../../disk'
import { counted, gigabytes, tr } from '../../language'

const props = defineProps<{ folders: DiskFolder[] }>()
const emit = defineEmits<{ open: [path: string] }>()

const showsAll = ref(false)
const shown = 10
const biggest = computed(() => Math.max(...props.folders.map(folderBytes), 1))
</script>

<template>
  <div>
    <h2 class="flex justify-between border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold">
      {{ tr('Largest folders', 'Folder terbesar') }}
      <span class="text-[13px] font-normal text-dim">{{ counted(folders.length, 'folder', 'folder') }}</span>
    </h2>
    <button v-for="folder in showsAll ? folders : folders.slice(0, shown)" :key="folder.path" :title="folder.path"
      class="flex w-full items-center gap-3.5 border-b border-line py-2.5 text-left hover:bg-rail" @click="emit('open', folder.path)">
      <span class="grid size-8 shrink-0 place-items-center rounded-lg" :style="{ color: color(groups[groupOf(folder)].tint), background: color(groups[groupOf(folder)].tint, 0.12) }">
        <component :is="groups[groupOf(folder)].icon" :size="16" :stroke-width="2.25" />
      </span>
      <span class="min-w-0 flex-1">
        <span class="block truncate text-[15px] font-medium">{{ name(folder.path) }}</span>
        <span class="block truncate text-[12.5px] text-dim">{{ folder.path }}</span>
      </span>
      <span class="hidden w-[150px] shrink-0 text-[13px] text-dim min-[1100px]:block">{{ groups[groupOf(folder)].title() }}</span>
      <span class="hidden w-[90px] shrink-0 min-[900px]:block" aria-hidden="true">
        <span class="block h-1.5 overflow-hidden rounded-full bg-track">
          <span class="block h-full rounded-full" :style="{ background: color(groups[groupOf(folder)].tint), width: `${Math.max((folderBytes(folder) / biggest) * 100, 2)}%` }" />
        </span>
      </span>
      <span v-if="folder.isReadable" class="w-[72px] shrink-0 text-right text-[15px] font-medium tabular-nums">{{ gigabytes(folderBytes(folder)) }}</span>
      <span v-else class="flex w-[72px] shrink-0 items-center justify-end gap-1 text-[12.5px] text-dim" :title="tr('Windows does not let Prune read it', 'Windows tidak mengizinkan Prune membacanya')">
        <EyeOff :size="13" />{{ tr('Hidden', 'Tersembunyi') }}
      </span>
      <ChevronRight :size="14" class="shrink-0 text-faint" />
    </button>
    <p v-if="!folders.length" class="border-b border-line py-4 text-sm text-dim">
      {{ tr('No folder could be measured. Try again.', 'Tidak ada folder yang bisa diukur. Coba lagi.') }}
    </p>
    <button v-if="folders.length > shown && !showsAll"
      class="mt-3.5 text-[14px] font-semibold text-accent hover:underline" @click="showsAll = true">
      {{ tr(`Show ${folders.length - shown} smaller folders`, `Tampilkan ${folders.length - shown} folder lain yang lebih kecil`) }}
    </button>
  </div>
</template>
