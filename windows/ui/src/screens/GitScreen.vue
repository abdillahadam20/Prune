<script setup lang="ts">
import { ChevronDown } from 'lucide-vue-next'
import { computed, onMounted, onUnmounted, ref, useTemplateRef, watch } from 'vue'
import BranchMenu from '../components/git/BranchMenu.vue'
import ChangesList from '../components/git/ChangesList.vue'
import ChangedFilePane from '../components/git/ChangedFilePane.vue'
import GitCards from '../components/git/GitCards.vue'
import GitNotice from '../components/git/GitNotice.vue'
import HistoryView from '../components/git/HistoryView.vue'
import ProjectPicker from '../components/git/ProjectPicker.vue'
import RecentCommits from '../components/git/RecentCommits.vue'
import SyncBar from '../components/git/SyncBar.vue'
import { closeGit, git, gitRepos, openGit, readCopy } from '../git'
import { tr } from '../language'
import { folderName } from '../wording'

const isPicking = ref(false)
const projectButton = useTemplateRef<HTMLButtonElement>('project')

// The scan may finish after this screen was opened, so the first project waits for it.
watch(gitRepos, (repos) => {
  if (git.repo && !repos.includes(git.repo)) closeGit()
  const first = repos[0]
  if (!git.repo && first) openGit(first)
}, { immediate: true })

/** Files change in the editor meanwhile. */
let timer = 0
async function keepReading() {
  if (document.visibilityState === 'visible') await readCopy()
  // Still on this screen after the wait?
  // Reading starts some twenty git programs, so less often beside another app. Coming back looks at once.
  if (timer !== -1) timer = window.setTimeout(keepReading, document.hasFocus() ? 4000 : 30_000)
}
function lookAgain() {
  git.looks++
  void readCopy()
}
onMounted(() => {
  if (git.folder) lookAgain()
  timer = window.setTimeout(keepReading, 4000)
  window.addEventListener('focus', lookAgain)
})
onUnmounted(() => {
  window.clearTimeout(timer)
  timer = -1
  window.removeEventListener('focus', lookAgain)
})

const name = computed(() => (git.repo ? folderName(git.repo) : 'Git'))
const chosenFile = computed(() => git.copy?.files.find((file) => file.path === git.file) ?? null)

function pick(repo: string) {
  close()
  // Picking the one already open only closes the picker.
  if (repo === git.repo) return
  openGit(repo)
}

/** Closing always hands the keyboard back to the button that opened the list. */
function close() {
  isPicking.value = false
  projectButton.value?.focus()
}
</script>

<template>
  <div class="flex min-w-0 flex-1 flex-col">
    <header class="shrink-0 space-y-3.5 px-8 pt-[26px] pb-3.5 wide:px-12">
      <div class="flex items-baseline gap-3.5">
        <div class="relative min-w-0">
          <button ref="project" type="button" :title="tr('Choose another project', 'Pilih proyek lain')" :disabled="!gitRepos.length"
            class="flex max-w-full items-center gap-2.5 text-[26px] leading-9 font-bold tracking-tight wide:text-[30px]" @click="isPicking = true">
            <span class="truncate">{{ name }}</span><ChevronDown :size="16" :stroke-width="3" class="shrink-0 text-dim" />
          </button>
          <ProjectPicker v-if="isPicking" @pick="pick" @close="close" />
        </div>
        <BranchMenu class="min-w-0" />
        <span class="flex-1" />
        <SyncBar />
      </div>
      <GitNotice />
      <GitCards />
    </header>
    <div v-if="git.tab === 'changes'" class="flex min-h-0 flex-1">
      <section class="flex w-[430px] shrink-0 flex-col border-r border-line wide:w-[560px]"><ChangesList /></section>
      <section class="flex min-w-0 flex-1 flex-col">
        <div class="min-h-0 flex-1 overflow-y-auto bg-paper p-7">
          <ChangedFilePane v-if="chosenFile" :key="chosenFile.path" :file="chosenFile" />
          <p v-else class="grid h-full place-items-center text-[14px] text-dim">{{ tr('Changed files are shown here.', 'File yang berubah tampil di sini.') }}</p>
        </div>
        <RecentCommits />
      </section>
    </div>
    <HistoryView v-else />
  </div>
</template>
