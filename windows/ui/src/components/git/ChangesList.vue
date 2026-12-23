<script setup lang="ts">
import { LoaderCircle } from 'lucide-vue-next'
import { type ChangedKind } from '../../api'
import { git, isTicked, selectFile, ticked, toggleAllFiles, toggleFile } from '../../git'
import { counted, tr } from '../../language'
import CommitForm from './CommitForm.vue'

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
    <template v-else>
    <label class="flex h-[30px] shrink-0 cursor-pointer items-center gap-2.5 px-8 text-[13px] text-dim min-[1320px]:px-14">
      <input type="checkbox" class="size-[18px] accent-brand" :disabled="git.running !== null" :checked="ticked.length === git.copy.files.length"
        :indeterminate="ticked.length > 0 && ticked.length < git.copy.files.length" @click.prevent="toggleAllFiles" />
      {{ tr(`${ticked.length} of ${counted(git.copy.files.length, 'file', 'file')} chosen`, `${ticked.length} dari ${git.copy.files.length} file dipilih`) }}
    </label>
    <div class="min-h-0 flex-1 overflow-y-auto px-5 py-1.5 min-[1320px]:px-11">
      <div v-for="file in git.copy.files" :key="file.path" class="flex items-center rounded-lg pl-3" :class="{ 'bg-selected': file.path === git.file }">
      <input type="checkbox" class="size-[18px] shrink-0 accent-brand" :aria-label="file.path" :disabled="git.running !== null" :checked="isTicked(file)" @change="toggleFile(file)" />
      <button type="button" :title="file.path" :aria-current="file.path === git.file ? 'true' : undefined"
        class="flex h-[38px] min-w-0 flex-1 items-center gap-2.5 rounded-lg px-3 text-left" @click="selectFile(file.path)">
        <span class="truncate text-[13.5px] text-ink">{{ nameOf(file.path) }}</span>
        <span class="min-w-0 flex-1 truncate text-[12px] text-dim">{{ folderOf(file.path) }}</span>
        <span v-if="file.mayHoldSecrets" class="shrink-0 text-[12px] text-amber">{{ tr('may hold passwords', 'mungkin berisi password') }}</span>
        <span class="shrink-0 text-[12px] font-medium" :class="tints[file.kind]">{{ title(file.kind) }}</span>
      </button>
      </div>
    </div>
    <CommitForm />
    </template>
  </template>
</template>
