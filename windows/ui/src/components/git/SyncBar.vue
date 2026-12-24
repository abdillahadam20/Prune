<script setup lang="ts">
import { computed } from 'vue'
import { git } from '../../git'
import { counted, tr } from '../../language'

const copy = computed(() => git.copy)

/** How the folder compares with the server. The cards below do the steps. */
const status = computed(() => {
  switch (git.running) {
    case 'commit': return tr('Committing…', 'Sedang commit…')
    case 'push': return tr('Pushing…', 'Sedang push…')
    case 'update': return tr('Asking the server…', 'Bertanya ke server…')
    case 'branch': return tr('Changing the branch…', 'Mengganti branch…')
  }
  const { remote, ahead, behind, isPublished } = copy.value!
  if (remote === null) return tr('Only on this PC, no server is set up.', 'Hanya di PC ini, belum terhubung ke server.')
  if (ahead > 0 && behind > 0) return tr(`${ahead} to push, ${behind} to get`, `${ahead} belum di-push, ${behind} belum diambil`)
  if (ahead > 0) return counted(ahead, 'commit', 'commit') + tr(' not pushed', ' belum di-push')
  if (behind > 0) return counted(behind, 'new commit', 'commit baru') + tr(' on the server', ' di server')
  return isPublished ? tr('Everything is pushed', 'Semua sudah di-push') : tr('Not on the server yet', 'Belum ada di server')
})
</script>

<template>
  <p v-if="copy" role="status" class="max-w-[320px] shrink-0 text-right text-[13px] text-dim">{{ status }}</p>
</template>
