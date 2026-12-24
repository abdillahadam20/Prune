<script setup lang="ts">
import { ChevronDown, Cloud, Folder, GitBranch, Plus } from 'lucide-vue-next'
import { computed, nextTick, ref, useTemplateRef } from 'vue'
import type { GitBranch as Branch, WorkItem } from '../../api'
import { branchName, createBranch, git, matches, openGit, openItem, switchTo } from '../../git'
import { ago, counted, sameFolder, tr } from '../../language'
import AskDialog from '../AskDialog.vue'
import { state } from '../../state'

/** The project's open folders, the branches this folder can move to, and a new branch. */
const isPicking = ref(false)
const query = ref('')
const pending = ref<string | null>(null)
const isNaming = ref(false)
const newName = ref('')
const button = useTemplateRef('button')
const search = useTemplateRef('search')

const current = computed(() => {
  if (git.copy) return git.copy.branch ?? tr('Not on any branch', 'Tidak di branch mana pun')
  return openItem.value?.worktree.branch ?? '…'
})
const from = computed(() => git.copy?.branch ?? tr('the current commit', 'commit yang sekarang'))
/** Nothing may change the folder while git is busy, before it is read, or in the middle of a merge. */
const isBlocked = computed(() => git.running !== null || !git.copy || git.copy.isUnfinished)
const folders = computed(() => (state.work?.items ?? [])
  .filter((item) => item.repo === git.repo && item.state.kind !== 'missing' && matches(`${item.worktree.branch ?? ''} ${item.worktree.path}`, query.value))
  .sort((a, b) => Number(b.worktree.isMain) - Number(a.worktree.isMain)))
/** A branch open in another folder cannot be taken twice, so it is left out. */
const offers = computed(() => git.branches.filter((branch) => !branch.folder && matches(branch.name, query.value)))
const typed = computed(() => {
  const name = branchName(query.value)
  return name && !git.branches.some((branch) => branch.name.toLowerCase() === name) ? name : null
})

async function open() {
  query.value = ''
  isPicking.value = true
  await nextTick()
  search.value?.focus()
}
function close() {
  isPicking.value = false
  button.value?.focus()
}
function openFolder(item: WorkItem) {
  close()
  if (git.repo && !sameFolder(item.worktree.path, git.folder)) openGit(git.repo, item.worktree.path)
}
function pick(branch: Branch) {
  close()
  // Switching replaces files, which a program at work here may not expect.
  if (openItem.value?.runningProgram) pending.value = branch.name
  else void switchTo(branch.name)
}
function create(text: string) {
  close()
  void createBranch(text)
}
function name() {
  close()
  newName.value = ''
  isNaming.value = true
}
/** Return takes the first open folder, then the first branch, then the new name. */
function take() {
  if (!query.value.trim()) return
  const [folder] = folders.value
  const [offer] = offers.value
  if (folder) return openFolder(folder)
  if (isBlocked.value) return
  if (offer) return pick(offer)
  if (typed.value) create(query.value)
}
function confirmSwitch() {
  const branch = pending.value
  pending.value = null
  if (branch) void switchTo(branch)
}
function confirmName() {
  isNaming.value = false
  void createBranch(newName.value)
}

const row = 'flex w-full items-center gap-2.5 rounded-lg px-2.5 py-1.5 text-left hover:bg-rail disabled:opacity-45'
const header = 'px-2.5 pt-2 pb-1 text-[12px] font-semibold text-dim'
</script>

<template>
  <div class="relative">
    <button ref="button" type="button" :disabled="!git.repo" :aria-label="`Branch: ${current}`" :aria-expanded="isPicking" :title="tr('Switch branch or folder', 'Ganti branch atau folder')"
      class="flex max-w-full items-center gap-1.5 text-[14.5px] text-dim" @click="open">
      <GitBranch :size="12" :stroke-width="2.5" class="shrink-0" /><span class="truncate">{{ current }}</span><ChevronDown :size="12" :stroke-width="3" class="shrink-0" />
    </button>
    <template v-if="isPicking">
      <div class="fixed inset-0 z-10" @click="close" />
      <div class="absolute top-full left-0 z-20 mt-1.5 w-[400px] rounded-xl border border-line bg-surface p-2 shadow-xl" @keydown.escape="close">
        <input ref="search" v-model="query" type="search" :aria-label="tr('Search, or name a new branch', 'Cari, atau beri nama branch baru')" :placeholder="tr('Search, or name a new branch', 'Cari, atau beri nama branch baru')"
          class="mb-1.5 h-9 w-full rounded-lg border border-line px-3 text-[13.5px] placeholder:text-faint" @keydown.enter.prevent="take" />
        <div class="max-h-[320px] overflow-y-auto text-[13.5px]">
          <p v-if="git.copy?.isUnfinished" class="p-2.5 text-[13px] text-dim">{{ tr('Finish the merge or rebase in this folder first.', 'Selesaikan dulu merge atau rebase di folder ini.') }}</p>
          <button v-if="!query.trim()" type="button" :disabled="isBlocked" :class="row" @click="name"><Plus :size="14" class="shrink-0 text-dim" />{{ tr('New branch…', 'Branch baru…') }}</button>
          <button v-else-if="typed" type="button" :disabled="isBlocked" :class="row" @click="create(query)">
            <Plus :size="14" class="shrink-0 text-dim" /><span class="min-w-0"><span class="block truncate">{{ tr(`Create ${typed}`, `Buat ${typed}`) }}</span><span class="block truncate text-[11.5px] text-dim">{{ tr(`Starts from ${from}`, `Dimulai dari ${from}`) }}</span></span>
          </button>
          <template v-if="folders.length">
            <h3 :class="header">{{ tr('Open folders', 'Folder yang terbuka') }}</h3>
            <button v-for="item in folders" :key="item.worktree.path" type="button" :title="item.worktree.path" :class="[row, { 'bg-selected': sameFolder(item.worktree.path, git.folder) }]"
              :aria-current="sameFolder(item.worktree.path, git.folder) ? 'true' : undefined" @click="openFolder(item)">
              <Folder :size="14" class="shrink-0 text-dim" />
              <span class="min-w-0 flex-1"><span class="block truncate">{{ item.worktree.branch ?? tr('no branch', 'tanpa branch') }}</span><span class="block truncate text-[11.5px] text-dim">{{ item.worktree.isMain ? tr('Project folder', 'Folder proyek') : item.worktree.path }}</span></span>
              <span class="shrink-0 text-[11.5px] text-dim">{{ item.uncommittedFiles ? counted(item.uncommittedFiles, 'changed file', 'file berubah') : item.lastCommit ? ago(item.lastCommit) : '' }}</span>
            </button>
          </template>
          <template v-if="offers.length">
            <h3 :class="header">{{ tr('Switch this folder to', 'Pindahkan folder ini ke') }}</h3>
            <button v-for="branch in offers" :key="branch.name" type="button" :disabled="isBlocked" :title="branch.name" :class="row" @click="pick(branch)">
              <component :is="branch.remote ? Cloud : GitBranch" :size="14" class="shrink-0 text-dim" />
              <span class="min-w-0 flex-1"><span class="block truncate">{{ branch.name }}</span><span v-if="branch.remote" class="block text-[11.5px] text-dim">{{ tr('Only on the server', 'Hanya ada di server') }}</span></span>
              <span class="shrink-0 text-[11.5px] text-dim">{{ ago(branch.date) }}</span>
            </button>
          </template>
          <p v-if="query.trim() && !typed && !folders.length && !offers.length" class="p-2.5 text-[13px] text-dim">{{ tr('No branch matches.', 'Tidak ada branch yang cocok.') }}</p>
        </div>
      </div>
    </template>
    <AskDialog v-if="pending" :icon="GitBranch" :action="tr('Switch', 'Pindah')" @cancel="pending = null" @confirm="confirmSwitch"
      :title="tr(`Switch to ${pending} while ${openItem?.runningProgram} is working here?`, `Pindah ke ${pending} saat ${openItem?.runningProgram} sedang bekerja di sini?`)">
      {{ tr('The files in this folder change under it.', 'File di folder ini akan berubah saat sedang dipakai.') }}
    </AskDialog>
    <AskDialog v-if="isNaming" :icon="Plus" :title="tr('New branch', 'Branch baru')" :action="tr('Create', 'Buat')" :is-ready="branchName(newName) !== ''" @cancel="isNaming = false" @confirm="confirmName">
      <p>{{ tr(`It starts from ${from}. Uncommitted changes come along.`, `Dimulai dari ${from}. Perubahan yang belum di-commit ikut terbawa.`) }}</p>
      <input v-model="newName" autofocus :aria-label="tr('Name', 'Nama')" :placeholder="tr('For example: fix the total', 'Contoh: perbaiki total')" class="mt-3.5 h-10 w-full rounded-[9px] border border-faint px-3 text-ink placeholder:text-faint" />
    </AskDialog>
  </div>
</template>
