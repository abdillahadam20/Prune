<script setup lang="ts">
import { ChevronRight, Eye } from 'lucide-vue-next'
import type { FolderEntry } from '../../api'
import { browser } from '../../browser'
import { about, lastChanged } from '../../files'
import { gigabytes } from '../../language'
import { folderName } from '../../wording'
import EntryTick from './EntryTick.vue'
import FilePreview from './FilePreview.vue'

defineProps<{ entries: FolderEntry[] }>()
defineEmits<{ open: [entry: FolderEntry] }>()
</script>

<template>
  <div>
    <div v-for="entry in entries" :key="entry.path" class="flex items-center gap-3.5 border-b border-line [contain-intrinsic-size:auto_58px] [content-visibility:auto]" :class="{ 'bg-rail': browser.shown?.path === entry.path }">
      <label class="grid h-[57px] w-7 shrink-0 place-items-center"><EntryTick :entry="entry" /></label>
      <button type="button" class="flex min-w-0 flex-1 items-center gap-3.5 py-2 text-left focus-visible:-outline-offset-2" :title="folderName(entry.path)" @click="$emit('open', entry)">
        <FilePreview :entry="entry" :symbol-size="17" class="size-[38px] shrink-0 rounded-lg" />
        <span class="min-w-0 flex-1"><span class="block truncate text-[14.5px] font-medium">{{ folderName(entry.path) }}</span><span class="block truncate text-[12.5px] text-dim">{{ about(entry) }}</span></span>
        <span class="w-[170px] shrink-0 truncate text-[13px] text-dim">{{ lastChanged(entry) }}</span>
        <span class="w-[70px] shrink-0 text-right text-[14.5px] font-medium tabular-nums">{{ gigabytes(entry.bytes) }}</span>
        <component :is="entry.kind === 'folder' ? ChevronRight : Eye" :size="15" class="shrink-0 text-faint" />
      </button>
    </div>
  </div>
</template>
