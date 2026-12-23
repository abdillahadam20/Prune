<script setup lang="ts">
import { ChevronDown, GitBranch } from 'lucide-vue-next'
import { computed, ref, useTemplateRef, watch } from 'vue'
import ChangesList from '../components/git/ChangesList.vue'
import ChangedFilePane from '../components/git/ChangedFilePane.vue'
import CommitDetail from '../components/git/CommitDetail.vue'
import HistoryList from '../components/git/HistoryList.vue'
import ProjectPicker from '../components/git/ProjectPicker.vue'
import { closeGit, git, gitRepos, openGit, openTab } from '../git'
import { counted, tr } from '../language'
import { folderName } from '../wording'

const isPicking = ref(false)
const projectButton = useTemplateRef<HTMLButtonElement>('project')

// The scan may finish after this screen was opened, so the first project waits for it.
watch(gitRepos, (repos) => {
  if (git.repo && !repos.includes(git.repo)) closeGit()
  const first = repos[0]
  if (!git.repo && first) openGit(first)
}, { immediate: true })

const name = computed(() => (git.repo ? folderName(git.repo) : 'Git'))
const branch = computed(() => {
  if (!git.copy) return '…'
  return git.copy.branch ?? tr('Not on any branch', 'Tidak di branch mana pun')
})

/** How the folder compares with the server, without asking it. */
const status = computed(() => {
  const copy = git.copy
  if (!copy) return ''
  if (copy.remote === null) return tr('Only on this PC, no server is set up.', 'Hanya di PC ini, belum terhubung ke server.')
  if (copy.ahead > 0 && copy.behind > 0) return tr(`${copy.ahead} to push, ${copy.behind} to get`, `${copy.ahead} belum di-push, ${copy.behind} belum diambil`)
  if (copy.ahead > 0) return counted(copy.ahead, 'commit', 'commit') + tr(' not pushed', ' belum di-push')
  if (copy.behind > 0) return counted(copy.behind, 'new commit', 'commit baru') + tr(' on the server', ' di server')
  return copy.isPublished ? tr('Everything is pushed', 'Semua sudah di-push') : tr('Not on the server yet', 'Belum ada di server')
})

const changes = computed(() => git.copy?.files.length ?? 0)
const chosenFile = computed(() => git.copy?.files.find((file) => file.path === git.file) ?? null)

const tabs = computed(() => [
  { id: 'changes' as const, title: tr('Changes', 'Perubahan'), count: changes.value },
  { id: 'history' as const, title: tr('History', 'Riwayat'), count: 0 },
])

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
  <div class="flex min-w-0 flex-1">
    <section class="flex min-w-0 flex-1 flex-col">
      <header class="shrink-0 px-8 pt-[58px] pb-3.5 min-[1320px]:px-14">
        <div class="relative">
          <button ref="project" type="button" :title="tr('Choose another project', 'Pilih proyek lain')" :disabled="!gitRepos.length"
            class="flex max-w-full items-center gap-2.5 text-[26px] font-bold tracking-tight min-[1320px]:text-[32px]" @click="isPicking = true">
            <span class="truncate">{{ name }}</span>
            <ChevronDown :size="14" :stroke-width="3" class="shrink-0 text-dim" />
          </button>
          <ProjectPicker v-if="isPicking" @pick="pick" @close="close" />
        </div>
        <p class="mt-1.5 flex items-center gap-1.5 text-[14.5px] text-dim"><GitBranch :size="12" :stroke-width="2.5" class="shrink-0" /><span class="truncate">{{ branch }}</span></p>
        <p v-if="status" class="mt-1.5 text-[13px] text-dim">{{ status }}</p>
        <div role="tablist" class="mt-3.5 flex gap-[22px] border-b border-line">
          <button v-for="tab in tabs" :key="tab.id" type="button" role="tab" :aria-selected="git.tab === tab.id"
            :aria-label="tab.count > 0 ? tab.title + ', ' + counted(tab.count, 'file', 'file') : tab.title"
            class="relative flex h-[34px] items-center gap-1.5 text-[14.5px]" :class="git.tab === tab.id ? 'font-semibold text-ink' : 'text-dim'"
            @click="openTab(tab.id)">
            {{ tab.title }}
            <span v-if="tab.count > 0" class="rounded-full bg-rail px-[7px] py-px text-[12px] font-medium">{{ tab.count }}</span>
            <span v-if="git.tab === tab.id" class="absolute inset-x-0 -bottom-px h-0.5 bg-ink" />
          </button>
        </div>
      </header>
      <ChangesList v-if="git.tab === 'changes'" />
      <HistoryList v-else />
    </section>
    <aside class="flex w-[390px] shrink-0 flex-col overflow-y-auto border-l border-line bg-paper px-7 pt-[62px] pb-10 min-[1320px]:w-[560px]">
      <CommitDetail v-if="git.tab === 'history' && git.commit" :key="git.commit" />
      <ChangedFilePane v-else-if="git.tab === 'changes' && chosenFile" :key="chosenFile.path" :file="chosenFile" />
      <p v-else class="text-[14px] text-dim">
        {{ git.tab === 'history' ? tr('Click a commit to see what changed.', 'Klik satu commit untuk melihat apa yang berubah.') : tr('Changed files are shown here.', 'File yang berubah tampil di sini.') }}
      </p>
    </aside>
  </div>
</template>
