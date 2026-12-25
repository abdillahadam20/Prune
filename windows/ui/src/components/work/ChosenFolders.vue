<script setup lang="ts">
import { Folder, LoaderCircle } from 'lucide-vue-next'
import { progress, progresses, type Progress } from '../../folders'
import { counted, tr } from '../../language'
import { chosenIn, projectsIn, state, stopChecking } from '../../state'
import { folderName } from '../../wording'
import FolderRows from './FolderRows.vue'
import SearchScope from './SearchScope.vue'

/** The folders the user chose. Prune works out by itself which parts are git projects. */
const STALE = 30 * 24 * 3600
const isStale = (date: number | null) => date !== null && Date.now() / 1000 - date > STALE
function groups(root: string) {
  const projects = projectsIn(root).sort((a, b) => (b.lastCommit ?? 0) - (a.lastCommit ?? 0))
  return (Object.keys(progresses) as Progress[]).map((id) => {
    const mine = projects.filter((item) => (isStale(item.lastCommit) ? 'untouched' : 'active') === id)
    const folders = (chosenIn(root)?.folders ?? []).filter((folder) => progress(folder) === id)
    const remark = [mine.length ? counted(mine.length, 'git project', 'proyek git') : '', folders.length ? counted(folders.length, 'folder', 'folder') : ''].filter(Boolean).join(', ')
    return { id, title: progresses[id].title(), note: progresses[id].note(), remark, projects: mine, folders }
  }).filter((group) => group.projects.length || group.folders.length)
}
</script>

<template>
  <section v-for="root in state.chosenRoots" :key="root" class="mb-8">
    <header class="mb-5 flex items-center gap-2.5">
      <Folder :size="18" fill="currentColor" class="shrink-0 text-blue" />
      <h2 class="shrink-0 text-xl font-bold">{{ folderName(root) }}</h2>
      <span class="min-w-0 flex-1 truncate text-[13px] text-dim" :title="root">{{ root }}</span>
      <button type="button" :title="tr('Prune stops checking it. The folder itself stays where it is.', 'Prune berhenti mengeceknya. Foldernya tetap ada di tempatnya.')" class="shrink-0 text-[13px] text-dim hover:text-ink hover:underline" @click="stopChecking(root)">{{ tr('Remove from list', 'Keluarkan dari daftar') }}</button>
    </header>
    <p v-if="!chosenIn(root) && state.scanFailed" class="text-[14px] text-dim">{{ tr('This folder was not read yet. Scan again.', 'Folder ini belum terbaca. Pindai ulang.') }}</p>
    <p v-else-if="!chosenIn(root)" class="flex items-center gap-2.5 text-[14px] text-dim"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading this folder…', 'Membaca folder ini…') }}</p>
    <p v-else-if="!chosenIn(root)?.isReachable" class="text-[14px] text-dim">{{ tr('This folder cannot be found. It was moved, or its disk is not connected.', 'Folder ini tidak ditemukan. Mungkin sudah dipindah, atau disknya belum tersambung.') }}</p>
    <p v-else-if="!groups(root).length" class="text-[14px] text-dim">{{ tr('There is nothing in this folder that Prune can show as work.', 'Tidak ada isi folder ini yang bisa ditampilkan sebagai pekerjaan.') }}</p>
    <FolderRows v-for="group in groups(root)" v-else :key="group.id" :title="group.title" :remark="group.remark" :note="group.note" :projects="group.projects" :folders="group.folders" />
  </section>
  <SearchScope />
</template>
