<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { type ChangedKind } from '../../api'
import { git, selectFile } from '../../git'
import { tr } from '../../language'

/** Files that changed since the last commit, against what the last read said. */
const tints: Record<ChangedKind, string> = { added: 'text-green', changed: 'text-blue', deleted: 'text-red' }

const title = (kind: ChangedKind) => ({
  added: tr('new', 'baru'),
  changed: tr('changed', 'diubah'),
  deleted: tr('deleted', 'dihapus'),
})[kind]

const nameOf = (path: string) => path.split('/').pop() ?? path
const folderOf = (path: string) => path.split('/').slice(0, -1).join('/')
</script>

<template>
  <template v-if="git.repo">
    <p v-if="!git.copy" class="flex items-center gap-2.5 px-8 text-dim min-[1320px]:px-14">
      <template v-if="git.isLoadingCopy"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading the changes…', 'Membaca perubahannya…') }}</template>
      <template v-else>{{ tr('Git cannot read this folder.', 'Git tidak bisa membaca folder ini.') }}</template>
    </p>
    <p v-else-if="!git.copy.files.length" class="px-8 text-dim min-[1320px]:px-14">{{ tr('Nothing changed since the last commit.', 'Tidak ada yang berubah sejak commit terakhir.') }}</p>
    <div v-else class="min-h-0 flex-1 overflow-y-auto px-5 py-1.5 min-[1320px]:px-11">
      <button v-for="file in git.copy.files" :key="file.path" type="button" :title="file.path" :aria-current="file.path === git.file ? 'true' : undefined"
        class="flex h-[38px] w-full items-center gap-2.5 rounded-lg px-3 text-left" :class="{ 'bg-selected': file.path === git.file }"
        @click="selectFile(file.path)">
        <span class="truncate text-[13.5px] text-ink">{{ nameOf(file.path) }}</span>
        <span class="min-w-0 flex-1 truncate text-[12px] text-dim">{{ folderOf(file.path) }}</span>
        <span v-if="file.mayHoldSecrets" class="shrink-0 text-[12px] text-amber">{{ tr('may hold passwords', 'mungkin berisi password') }}</span>
        <span class="shrink-0 text-[12px] font-medium" :class="tints[file.kind]">{{ title(file.kind) }}</span>
      </button>
    </div>
  </template>
</template>
