<script setup lang="ts">
import type { FolderEntry } from '../../api'
import { browser, isTicked } from '../../browser'
import { about, lastChanged } from '../../files'
import { gigabytes } from '../../language'
import { folderName } from '../../wording'
import EntryTick from './EntryTick.vue'
import FilePreview from './FilePreview.vue'

defineProps<{ entries: FolderEntry[] }>()
defineEmits<{ open: [entry: FolderEntry] }>()
const isMarked = (entry: FolderEntry) => isTicked(entry) || browser.shown?.path === entry.path
</script>

<template>
  <div class="grid grid-cols-[repeat(auto-fill,minmax(158px,1fr))] gap-x-3 gap-y-[18px]">
    <!-- Those off the screen are not drawn, so a folder with thousands of files stays quick. -->
    <div v-for="entry in entries" :key="entry.path" class="relative min-w-0 [contain-intrinsic-size:auto_165px] [content-visibility:auto]">
      <button type="button" class="block w-full rounded-xl text-left focus-visible:-outline-offset-2" :title="`${folderName(entry.path)}\n${about(entry)}`" @click="$emit('open', entry)">
        <span class="relative block h-[122px]">
          <FilePreview :entry="entry" :symbol-size="38" class="size-full rounded-xl" />
          <span class="absolute right-2 bottom-2 rounded-md bg-surface px-2 text-xs leading-[22px] font-semibold tabular-nums">{{ gigabytes(entry.bytes) }}</span>
          <i v-if="isMarked(entry)" class="absolute inset-0 rounded-xl border-2 border-accent" />
        </span>
        <span class="mt-[7px] block truncate text-[13px] font-medium">{{ folderName(entry.path) }}</span>
        <span class="block truncate text-xs text-dim">{{ lastChanged(entry) }}</span>
      </button>
      <label class="absolute top-1.5 left-1.5 grid size-7 place-items-center rounded-lg bg-surface/90"><EntryTick :entry="entry" /></label>
    </div>
  </div>
</template>
