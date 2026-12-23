<script setup lang="ts">
import { ChevronRight, Copy, LoaderCircle } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { gitCommitDiff, type CommitFile } from '../../api'
import { git } from '../../git'
import { stamp, tr } from '../../language'
import DiffPane from './DiffPane.vue'

/** The whole message of one commit and the files it changed. */
const opened = ref<string | null>(null)

const details = computed(() => git.details)

const note = (file: CommitFile) => (file.added === null ? tr('Not a text file.', 'Bukan file teks.') : tr('No text changed.', 'Tidak ada teks yang berubah.'))

function read(file: CommitFile) {
  return async () => {
    const { repo, commit } = git
    if (!repo || !commit) return null
    return gitCommitDiff(repo, commit, file.path)
  }
}

function copy() {
  const hash = details.value?.hash
  if (hash && navigator.clipboard) void navigator.clipboard.writeText(hash).catch(() => {})
}
</script>

<template>
  <p v-if="git.isLoadingDetails" class="flex items-center gap-2.5 text-dim" role="status"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading the commit…', 'Membaca commit…') }}</p>
  <p v-else-if="git.detailsFailed" class="text-dim">{{ tr('Git cannot read this commit.', 'Git tidak bisa membaca commit ini.') }}</p>
  <template v-else-if="details">
    <div>
      <h2 class="text-[19px] font-bold text-ink">{{ details.subject }}</h2>
      <p class="mt-2 text-[13px] text-dim">{{ details.author }}, {{ stamp(details.date) }}</p>
      <p v-if="details.body" class="mt-4 text-[14px] leading-[1.55] whitespace-pre-wrap text-ink">{{ details.body }}</p>
      <button type="button" class="mt-4 flex h-7 items-center gap-1.5 rounded-md px-2 text-[12.5px] text-dim hover:bg-rail"
        :title="tr(`Copy the commit's full number`, 'Salin nomor lengkap commit')" @click="copy">
        <Copy :size="12" />{{ details.hash.slice(0, 7) }}
      </button>
    </div>
    <section class="mt-6">
      <h3 class="flex justify-between border-b-[1.5px] border-ink/85 pb-2.5 text-[15px] font-semibold text-ink">
        {{ details.isMerge ? tr('Brought in by this merge', 'Dibawa masuk oleh merge ini') : tr('Changed files', 'File yang berubah') }}
        <span class="text-[13px] font-normal text-dim">{{ details.files.length }}</span>
      </h3>
      <div v-for="file in details.files" :key="file.path">
        <button type="button" :aria-expanded="opened === file.path" :title="file.oldPath ? file.oldPath + ' → ' + file.path : file.path"
          class="flex h-9 w-full items-center gap-2 text-left text-[12.5px] font-medium" @click="opened = opened === file.path ? null : file.path">
          <ChevronRight :size="12" :stroke-width="2.5" class="shrink-0 text-faint transition-transform" :class="{ 'rotate-90': opened === file.path }" />
          <span class="min-w-0 flex-1 truncate text-ink">{{ file.path }}</span>
          <span v-if="file.added" class="shrink-0 text-green">+{{ file.added }}</span>
          <span v-if="file.removed" class="shrink-0 text-red">−{{ file.removed }}</span>
        </button>
        <div v-if="opened === file.path" class="pb-3">
          <DiffPane :key="file.path" :read="read(file)" :empty="note(file)" />
        </div>
        <div class="h-px bg-line" />
      </div>
    </section>
  </template>
</template>
