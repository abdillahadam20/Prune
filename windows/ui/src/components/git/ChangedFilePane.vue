<script setup lang="ts">
import { gitFileDiff, type GitFile } from '../../api'
import { git } from '../../git'
import { tr } from '../../language'
import DiffPane from './DiffPane.vue'

/** One changed file against the last commit. */
const props = defineProps<{ file: GitFile }>()

async function read() {
  const repo = git.repo
  if (!repo) return null
  return gitFileDiff(repo, props.file.path)
}
</script>

<template>
  <div class="space-y-3.5">
    <h2 class="text-[15px] font-semibold break-all text-ink">{{ file.path }}</h2>
    <DiffPane :key="file.path" :read="read" :empty="tr('No text to show.', 'Tidak ada teks yang bisa ditampilkan.')" />
  </div>
</template>
