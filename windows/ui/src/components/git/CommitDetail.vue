<script setup lang="ts">
import { ArrowUpRight, ChevronRight, Copy, GitBranch, LoaderCircle } from 'lucide-vue-next'
import { computed, ref, watch } from 'vue'
import { gitCommitDiff, gitOpenCommit, type BranchLine, type CommitFile } from '../../api'
import { color } from '../../colors'
import { git } from '../../git'
import { tintOf } from '../../history'
import { counted, stamp, tr } from '../../language'
import DiffPane from './DiffPane.vue'
import PersonBadge from './PersonBadge.vue'

/** The whole message of one commit and the files it changed. */
const props = defineProps<{ /** The project's branches, for the colour each has in the history. */ lines: BranchLine[] }>()
const opened = ref<string | null>(null)

const details = computed(() => git.details)
// One look at the first change says more than a list of names.
watch(details, (read) => { opened.value = read?.files.find((file) => file.added !== null)?.path ?? null }, { immediate: true })
const added = computed(() => details.value?.files.reduce((sum, file) => sum + (file.added ?? 0), 0) ?? 0)
const removed = computed(() => details.value?.files.reduce((sum, file) => sum + (file.removed ?? 0), 0) ?? 0)
/** The branch the commit is on: the one being looked at first, then the one you are on. */
const branch = computed(() => {
  const names = details.value?.branches ?? []
  const looked = typeof git.scope === 'object' ? git.scope.branch : null
  const name = [looked, git.copy?.branch].find((wanted) => wanted && names.includes(wanted)) ?? names[0]
  if (!name) return null
  const line = props.lines.find((known) => known.name === name)
  return { name, tint: line ? tintOf(line) : 'dim' as const, others: names.filter((other) => other !== name) }
})
const nameOf = (path: string) => path.split('/').pop() ?? path
const folderOf = (path: string) => path.split('/').slice(0, -1).join('/')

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
function openPage() {
  const { repo, commit } = git
  if (repo && commit) gitOpenCommit(repo, commit).catch(() => { git.notice = { kind: 'problem', text: tr('The page could not be opened.', 'Halamannya tidak bisa dibuka.') } })
}
const quiet = 'flex h-8 items-center gap-1.5 rounded-lg border border-line bg-surface px-3 text-[13px] font-medium hover:bg-rail'
</script>

<template>
  <p v-if="git.isLoadingDetails" class="flex items-center gap-2.5 text-dim" role="status"><LoaderCircle :size="15" class="animate-spin" />{{ tr('Reading the commit…', 'Membaca commit…') }}</p>
  <p v-else-if="git.detailsFailed" class="text-dim">{{ tr('Git cannot read this commit.', 'Git tidak bisa membaca commit ini.') }}</p>
  <template v-else-if="details">
    <div>
      <h2 class="text-[19px] font-bold text-ink">{{ details.subject }}</h2>
      <p class="mt-3 flex items-center gap-2.5 text-[13px] text-dim"><PersonBadge :name="details.author" />{{ details.author }}, {{ stamp(details.date) }}</p>
      <div v-if="branch" class="mt-3">
        <p class="inline-flex max-w-full items-start gap-1.5 rounded-lg px-2.5 py-[5px] text-[13px] leading-[18px] font-semibold" :style="{ color: color(branch.tint), background: color(branch.tint, 0.12) }"><GitBranch :size="13" :stroke-width="2.5" aria-label="Branch" class="mt-[2.5px] shrink-0" /><span class="min-w-0 wrap-anywhere">{{ branch.name }}</span></p>
        <p v-if="branch.others.length" :title="branch.others.join('\n')" class="mt-1.5 text-[12px] wrap-anywhere text-dim">{{ branch.others.length === 1 ? tr('Also on ', 'Juga ada di ') + branch.others[0] : tr(`Also on ${branch.others.length} other branches`, `Juga ada di ${branch.others.length} branch lain`) }}</p>
      </div>
      <p v-if="details.body" class="mt-4 text-[14px] leading-[1.55] whitespace-pre-wrap text-ink">{{ details.body }}</p>
      <div class="mt-[18px] flex gap-2">
        <button type="button" :class="quiet" :title="tr(`Copy the commit's full number`, 'Salin nomor lengkap commit')" @click="copy"><Copy :size="13" />{{ details.hash.slice(0, 7) }}</button>
        <button v-if="details.page" type="button" :class="quiet" @click="openPage"><ArrowUpRight :size="13" />{{ tr('Open on ', 'Buka di ') + (details.page.split('/')[2]?.includes('gitlab') ? 'GitLab' : 'GitHub') }}</button>
      </div>
    </div>
    <section class="mt-5">
      <p class="flex items-center gap-3 border-b border-line pb-3.5 text-[13px] font-semibold whitespace-nowrap">
        {{ counted(details.files.length, 'file', 'file') + (details.isMerge ? tr(' brought in', ' dibawa masuk') : '') }}
        <span v-if="added" class="text-green">+{{ added }}</span><span v-if="removed" class="text-red">−{{ removed }}</span>
        <span v-if="added + removed" aria-hidden="true" class="flex h-[7px] flex-1 gap-[3px]"><i v-if="added" class="min-w-1 rounded-full bg-green" :style="{ flex: added }" /><i v-if="removed" class="min-w-1 rounded-full bg-red" :style="{ flex: removed }" /></span>
      </p>
      <div v-for="file in details.files" :key="file.path">
        <button type="button" :aria-expanded="opened === file.path" :title="file.oldPath ? file.oldPath + ' → ' + file.path : file.path"
          class="flex h-9 w-full items-center gap-2 text-left text-[12.5px] font-medium" @click="opened = opened === file.path ? null : file.path">
          <ChevronRight :size="12" :stroke-width="2.5" class="shrink-0 text-faint transition-transform" :class="{ 'rotate-90': opened === file.path }" />
          <span class="max-w-[70%] shrink-0 truncate text-[13px]" :class="{ 'font-semibold': opened === file.path }">{{ nameOf(file.path) }}</span><span class="min-w-0 flex-1 truncate font-normal text-dim">{{ folderOf(file.path) }}</span>
          <span v-if="file.added" class="shrink-0 text-green">+{{ file.added }}</span>
          <span v-if="file.removed" class="shrink-0 text-red">−{{ file.removed }}</span>
        </button>
        <div v-if="opened === file.path" class="pb-3">
          <DiffPane :key="file.path" :read="read(file)" :empty="note(file)" :at-first="14" />
        </div>
        <div class="h-px bg-line" />
      </div>
    </section>
  </template>
</template>
