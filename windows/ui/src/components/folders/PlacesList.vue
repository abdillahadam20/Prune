<script setup lang="ts">
import { ChevronRight, Folder, LoaderCircle, Plus, X } from 'lucide-vue-next'
import { computed, watch } from 'vue'
import { contentsOf, openFolder, readMissing } from '../../browser'
import { color } from '../../colors'
import { byKind, bytesOf, kinds } from '../../files'
import { ago, counted, gigabytes, sameFolder, tr } from '../../language'
import { state, stopChecking } from '../../state'
import { folderName } from '../../wording'
import GroupHeader from '../GroupHeader.vue'

/** Every folder the user can look through, with what fills it. A click opens it. */
defineEmits<{ add: [] }>()
const places = computed(() => (state.work?.places ?? []).map((path) => {
  const contents = contentsOf(path)
  const newest = Math.max(0, ...(contents?.entries.map((entry) => entry.touchedAt) ?? []))
  return {
    path, isRead: !!contents, bytes: bytesOf(contents?.entries ?? []), parts: byKind(contents?.entries ?? []).filter(({ bytes }) => bytes),
    root: state.chosenRoots.find((root) => sameFolder(root, path)),
    subtitle: !contents ? tr('Reading…', 'Membaca…') : !contents.isReadable ? tr('Cannot be read', 'Tidak bisa dibaca')
      : newest ? counted(contents.entries.length, 'item', 'isi') + tr(', changed ', ', diubah ') + ago(newest) : tr('Empty', 'Kosong'),
  }
}).sort((a, b) => b.bytes - a.bytes))
const biggest = computed(() => Math.max(1, ...places.value.map(({ bytes }) => bytes)))
watch(() => state.work?.places, (now) => { if (now) void readMissing(now) }, { immediate: true })
</script>

<template>
  <section>
    <GroupHeader :title="tr('Folders to tidy up', 'Folder yang bisa dirapikan')" :remark="counted(places.length, 'folder', 'folder')" :note="tr('Click a folder to see everything in it, sorted into groups. Nothing is ticked for you.', 'Klik satu folder untuk melihat semua isinya, sudah dikelompokkan. Tidak ada yang dicentang otomatis.')" />
    <div v-for="place in places" :key="place.path" class="flex items-center gap-1 border-b border-line">
      <button type="button" class="flex h-[84px] min-w-0 flex-1 items-center gap-3.5 text-left" :title="place.path" @click="openFolder(place.path)">
        <span class="grid size-11 shrink-0 place-items-center rounded-[11px] bg-blue/12 text-blue"><Folder :size="21" /></span>
        <span class="w-[200px] shrink-0 wide:w-[230px]"><span class="block truncate text-[15.5px] font-semibold">{{ folderName(place.path) }}</span><span class="block truncate text-[12.5px] text-dim">{{ place.subtitle }}</span></span>
        <span class="flex h-[26px] min-w-0 flex-1" aria-hidden="true">
          <span class="flex gap-[3px]" :style="{ width: `${place.bytes / biggest * 100}%` }"><i v-for="part in place.parts" :key="part.kind" class="min-w-0.5 rounded-[5px]" :style="{ flex: `${part.bytes} 0 0`, background: color(kinds[part.kind].tint) }" /></span>
        </span>
        <span v-if="place.isRead" class="w-[74px] shrink-0 text-right text-[15px] font-semibold tabular-nums">{{ gigabytes(place.bytes) }}</span>
        <LoaderCircle v-else :size="16" class="shrink-0 animate-spin text-dim" />
        <ChevronRight :size="15" class="shrink-0 text-faint" />
      </button>
      <button v-if="place.root" type="button" class="grid size-7 shrink-0 place-items-center rounded-lg text-dim hover:bg-rail" :title="tr('Remove from list. The folder itself stays where it is.', 'Keluarkan dari daftar. Foldernya tetap ada di tempatnya.')" :aria-label="tr('Remove from list', 'Keluarkan dari daftar')" @click="stopChecking(place.root)"><X :size="14" /></button>
    </div>
    <button type="button" class="flex h-[84px] w-full items-center gap-3.5 text-left disabled:opacity-45" :disabled="state.isRunningPlan" @click="$emit('add')">
      <span class="grid size-11 shrink-0 place-items-center rounded-[11px] bg-accent/12 text-accent"><Plus :size="20" /></span>
      <span><span class="block text-[15.5px] font-semibold">{{ tr('Add another folder', 'Tambah folder lain') }}</span><span class="block text-[12.5px] text-dim">{{ tr('Any folder works, also on another disk.', 'Folder mana pun bisa, termasuk di disk lain.') }}</span></span>
    </button>
  </section>
</template>
