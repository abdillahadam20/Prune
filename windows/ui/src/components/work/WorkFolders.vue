<script setup lang="ts">
import { Folder, FolderOpen, Globe, X } from 'lucide-vue-next'
import type { Category } from '../../api'
import { counted, tr } from '../../language'
import { state, workFolders } from '../../state'
import { folderName, groups } from '../../wording'
import GroupHeader from '../GroupHeader.vue'

/** One card for every folder with projects. Picking one shows only what is going on there. */
const words: Record<Category, () => string> = {
  active: () => tr('in progress', 'dikerjakan'), done: () => tr('finished, safe to delete', 'selesai, aman dihapus'), needsCheck: () => tr('to look at', 'perlu dicek'),
}
const lines = (folder: (typeof workFolders.value)[number]) => (['active', 'done', 'needsCheck'] as Category[])
  .map((category) => ({ category, count: folder.items.filter((item) => item.category === category).length })).filter(({ count }) => count)
</script>

<template>
  <section v-if="workFolders.length > 1" class="mb-8">
    <GroupHeader :title="tr('By folder', 'Per folder')" :note="tr('Projects in your home folder are found by themselves. Add another place with Choose folder.', 'Proyek di folder home ditemukan otomatis. Tambah tempat lain lewat Pilih folder.')" />
    <div class="mt-2.5 grid grid-cols-[repeat(auto-fill,minmax(215px,1fr))] gap-2.5">
      <button v-for="folder in workFolders" :key="folder.path" type="button" :title="folder.path" :aria-pressed="state.workFolder === folder.path"
        class="min-h-[126px] rounded-xl p-3.5 text-left align-top ring-inset" :class="state.workFolder === folder.path ? 'bg-accent/10 ring-[1.5px] ring-accent' : 'bg-rail hover:bg-selected'"
        @click="state.workFolder = state.workFolder === folder.path ? null : folder.path">
        <span class="flex h-full flex-col gap-1 text-[12.5px] text-dim">
          <span class="mb-1 flex items-center gap-2 text-[14.5px] font-semibold text-ink">
            <component :is="state.workFolder === folder.path ? FolderOpen : Folder" :size="15" :class="state.workFolder === folder.path ? 'text-accent' : 'text-dim'" />
            <span class="min-w-0 flex-1 truncate">{{ folderName(folder.path) }}</span><X v-if="state.workFolder === folder.path" :size="13" class="text-dim" />
          </span>
          <span v-for="{ category, count } in lines(folder)" :key="category" class="flex items-center gap-1.5"><component :is="groups[category].icon" :size="12" :stroke-width="2.25" :class="groups[category].tint.split(' ')[0]" />{{ count }} {{ words[category]() }}</span>
          <span v-if="folder.servers" class="flex items-center gap-1.5"><Globe :size="12" :stroke-width="2.25" class="text-violet" />{{ counted(folder.servers, 'server running', 'server jalan').replace('server runnings', 'servers running') }}</span>
        </span>
      </button>
    </div>
  </section>
</template>
