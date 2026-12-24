<script setup lang="ts">
import { gitFileDiff, type GitFile } from '../../api'
import { git } from '../../git'
import { tr } from '../../language'
import DiffPane from './DiffPane.vue'

/** One changed file against the last commit. */
const props = defineProps<{ file: GitFile }>()

async function read() {
  return git.folder ? gitFileDiff(git.folder, props.file.path) : null
}
</script>

<template>
  <div class="space-y-3.5">
    <h2 class="text-[15px] font-semibold break-all text-ink">{{ file.path }}</h2>
    <DiffPane :key="`${file.path} ${git.looks}`" :read="read" :empty="tr('No text to show.', 'Tidak ada teks yang bisa ditampilkan.')" />
  </div>
</template>
