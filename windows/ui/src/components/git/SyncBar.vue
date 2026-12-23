<script setup lang="ts">
import { ArrowDown, ArrowUp, ArrowUpRight } from 'lucide-vue-next'
import { computed, ref } from 'vue'
import { gitOpenRequest } from '../../api'
import { git, push, update } from '../../git'
import { counted, tr } from '../../language'
import AskDialog from '../AskDialog.vue'

const isAsking = ref(false)
const copy = computed(() => git.copy)

/** How the folder compares with the server. */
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
const question = computed(() => {
  const commits = counted(copy.value?.ahead ?? 0, 'commit', 'commit')
  const target = `${copy.value?.remote}/${copy.value?.branch}`
  return tr(`Push ${commits} to ${target}?`, `Push ${commits} ke ${target}?`)
})

function confirm() {
  isAsking.value = false
  void push()
}
function openRequest() {
  if (!git.folder) return
  gitOpenRequest(git.folder).catch(() => { git.notice = { kind: 'problem', text: tr('The page could not be opened.', 'Halamannya tidak bisa dibuka.') } })
}

const quiet = 'flex h-8 shrink-0 items-center gap-1.5 rounded-lg px-3 text-[13px] font-medium disabled:opacity-45'
const plain = 'border border-line hover:bg-rail'
const tinted = 'bg-brand/11 text-brand hover:bg-brand/18'
</script>

<template>
  <div v-if="copy" class="mt-1.5 flex min-h-8 items-center gap-2">
    <p role="status" class="min-w-0 flex-1 text-[13px] text-dim">{{ status }}</p>
    <template v-if="copy.remote !== null && copy.branch !== null">
      <button type="button" :disabled="git.running !== null" :class="[quiet, plain]" :title="tr('Asks the server for new commits', 'Mengambil commit baru dari server')" @click="update"><ArrowDown :size="14" />{{ tr('Get updates', 'Perbarui') }}</button>
      <button v-if="copy.ahead > 0" type="button" :disabled="git.running !== null" :class="[quiet, tinted]" @click="isAsking = true"><ArrowUp :size="14" />Push {{ copy.ahead }}</button>
      <button v-else-if="copy.canRequest && copy.isPublished && copy.branch !== copy.mainBranch" type="button" :disabled="git.running !== null" :class="[quiet, tinted]"
        :title="tr('Opens the form in your browser, already filled in', 'Membuka formulirnya di browser, sudah terisi')" @click="openRequest"><ArrowUpRight :size="14" />{{ tr('Create PR', 'Buat PR') }}</button>
    </template>
    <AskDialog v-if="isAsking" :icon="ArrowUp" :title="question" action="Push" @cancel="isAsking = false" @confirm="confirm">
      {{ copy.branch === copy.mainBranch
        ? tr('This is the main branch. Everyone who works on the project gets these commits.', 'Ini branch utama. Semua orang di proyek ini akan menerima commit ini.')
        : tr('Others who can open the project will see these commits.', 'Orang lain yang bisa membuka proyek ini akan melihat commit ini.') }}
    </AskDialog>
  </div>
</template>
