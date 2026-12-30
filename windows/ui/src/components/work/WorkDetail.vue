<script setup lang="ts">
import { ArrowUpRight, Clock, Folder, FolderOpen, GitBranch, GitGraph, GitPullRequest, HardDrive, LoaderCircle, Pencil, SquareTerminal, Zap } from 'lucide-vue-next'
import { computed, ref, watch } from 'vue'
import { openPullRequest, openWith, openWorkIn, workDetails, type ChangedKind, type WorkDetails, type WorkItem } from '../../api'
import { git, openGit, selectCommit } from '../../git'
import { ago, counted, gigabytes, tr } from '../../language'
import { pullSummary } from '../../pulls'
import { go, planItemOf, state } from '../../state'
import { branchToReturnTo, displayName, groups, isDetachedInMain, isMergedOnGitHub, leftoverAdvice, localNotes, reason, subtitle } from '../../wording'
import ActionButton from './ActionButton.vue'
import DetailList from './DetailList.vue'
import DetailPage from './DetailPage.vue'
import OpenInMenu from './OpenInMenu.vue'
import PlanButton from './PlanButton.vue'
import ServerList from './ServerList.vue'

const props = defineProps<{ item: WorkItem }>()
const details = ref<WorkDetails | null>(null)
const detailsFailed = ref(false)
const problem = ref<string | null>(null)

// Read again whenever a new scan brings a new item. A slow answer for the one before is dropped.
watch(() => props.item, async (item) => {
  details.value = null
  detailsFailed.value = false
  const answer = await workDetails(item.worktree.path).catch(() => null)
  if (item !== props.item) return
  details.value = answer
  detailsFailed.value = !answer
}, { immediate: true })

const isMissing = computed(() => props.item.state.kind === 'missing')
const group = computed(() => groups[props.item.category])
const bytes = computed(() => state.cleanable?.worktrees.find(({ path }) => path === props.item.worktree.path)?.bytes ?? null)
const planItem = computed(() => planItemOf(props.item))

const statement = computed(() => {
  const { item } = props
  if (item.runningProgram) return tr(`${item.runningProgram} is working here right now.`, `${item.runningProgram} sedang bekerja di sini.`)
  if (item.worktree.isMain) return item.uncommittedFiles === 0 && !branchToReturnTo(item) ? tr('Everything in this project is committed.', 'Semua isi proyek ini sudah di-commit.') : `${reason(item)}.`
  if (item.category === 'active') return tr('This task is still in progress.', 'Pekerjaan ini masih berjalan.')
  if (item.category === 'needsCheck') return `${reason(item)}.`
  return isMissing.value ? tr("The folder is gone, only git's record is left.", 'Foldernya sudah tidak ada, tinggal catatannya di git.')
    : tr('Everything in this task is already in the main version.', 'Semua perubahan di pekerjaan ini sudah masuk ke versi utama.')
})
/** What deleting would mean, or what has to happen first. */
const advice = computed(() => {
  const { item } = props
  if (item.worktree.isMain) return tr('This is the project itself, so Prune only shows it. Extra copies made for one task are listed separately.', 'Ini proyeknya sendiri, jadi Prune hanya menampilkannya. Salinan untuk tugas tertentu muncul terpisah.')
  if (item.servers.length) return tr('It cannot be deleted while its server runs. Stop the server below first.', 'Tidak bisa dihapus selama server-nya masih jalan. Hentikan dulu server di bawah.')
  if (item.runningProgram) return tr('It cannot be deleted while a program uses it. Close the program first, then scan again.', 'Tidak bisa dihapus selama masih dipakai. Tutup programnya dulu, lalu pindai ulang.')
  if (item.category === 'done') {
    const size = bytes.value === null ? tr('its space', 'ruangnya') : gigabytes(bytes.value)
    if (isMergedOnGitHub(item)) return tr(`GitHub merged exactly these commits. Deleting the task frees ${size} once you run the plan, and the branch is kept.`, `GitHub sudah menggabungkan persis commit ini. Menghapusnya membebaskan ${size} setelah rencana dijalankan, dan branch-nya tetap disimpan.`)
    return tr(`Deleting it loses nothing and frees ${size} once you run the plan.`, `Menghapusnya tidak menghilangkan apa pun, dan membebaskan ${size} setelah rencana dijalankan.`)
  }
  if (isMissing.value) return tr('Its drive may not be connected. Connect it, then scan again.', 'Mungkin drive-nya belum tersambung. Sambungkan, lalu pindai ulang.')
  if (item.worktree.isLocked) return tr('Someone locked it with git worktree lock. Unlock it there first.', 'Dikunci dengan git worktree lock. Buka dulu kuncinya di git.')
  const leftover = leftoverAdvice(item)
  if (leftover) return leftover
  if (item.uncommittedFiles !== 0) return tr('It has changes that are not committed, so Prune does not tick it for you. Commit them first, or add it to the plan if they may go.', 'Masih ada perubahan yang belum di-commit, jadi Prune tidak mencentangnya sendiri. Commit dulu, atau masukkan ke rencana kalau boleh hilang.')
  const local = details.value?.localFiles ?? []
  const isMerged = item.state.kind === 'merged' || isMergedOnGitHub(item)
  if (isMerged && local.length && local.every(({ kind }) => kind === 'rebuilt')) return tr('The code is merged, and the files below are only build files that the project makes again. Prune does not tick it for you. Add it to the plan if it may go.', 'Kodenya sudah digabung, dan file di bawah ini cuma hasil build yang bisa dibuat lagi. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau boleh dihapus.')
  if (isMerged) return item.localOnlyFiles
    ? tr('The code is merged, but the files below are not in git and differ from your main folder. Deleting the task would lose them. Copy what you need to the main folder, then scan again.', 'Kodenya sudah digabung, tapi file di bawah ini tidak ada di git dan berbeda dengan yang di folder utama. Kalau pekerjaan ini dihapus, file itu hilang. Salin yang kamu butuhkan ke folder utama, lalu pindai ulang.')
    : tr('The code is merged, but Prune could not check for files that exist only here. Look inside before you delete it.', 'Kodenya sudah digabung, tapi Prune tidak bisa memeriksa apakah ada file yang cuma ada di sini. Lihat dulu isinya sebelum dihapus.')
  if (item.state.kind === 'detached') {
    if (isDetachedInMain(item)) return item.localOnlyFiles?.length === 0
      ? tr('It has no branch of its own, and the main version already has its commits. Prune does not tick it for you. Add it to the plan if you no longer need it.', 'Tidak punya branch sendiri, dan commit-nya sudah ada di versi utama. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau sudah tidak dibutuhkan.')
      : tr('The main version already has its commits, but some files here may exist only in this folder. Copy what you need first.', 'Commit-nya sudah ada di versi utama, tapi bisa jadi ada file yang cuma ada di folder ini. Salin dulu yang kamu butuhkan.')
    if (item.holder) return tr(`It has no branch of its own. Its commits are also on ${item.holder.name}, and that branch stays if you delete this folder.`, `Tidak punya branch sendiri. Commit-nya juga ada di ${item.holder.name}, dan branch itu tetap ada kalau folder ini kamu hapus.`)
    return tr('No branch holds its commits. If you delete it, they can be lost. Make a branch from it first if you want to keep them.', 'Tidak ada branch yang menyimpan commit-nya. Kalau dihapus, commit itu bisa hilang. Buat branch dulu dari sini kalau mau disimpan.')
  }
  return tr('Its commits are not in the main version yet, so Prune does not tick it for you. If you delete it, the branch stays.', 'Isinya belum masuk ke versi utama, jadi Prune tidak mencentangnya sendiri. Kalau kamu hapus, branch-nya tetap ada.')
})

const facts = computed(() => {
  const { worktree, uncommittedFiles, pullRequest } = props.item
  const unknown = tr('Unknown', 'Tidak diketahui')
  const none = tr('None', 'Tidak ada')
  const later = (value: (found: WorkDetails) => string) => (details.value ? value(details.value) : detailsFailed.value ? unknown : '…')
  return [
    { icon: GitBranch, label: tr('Branch', 'Nama branch'), value: worktree.branch ?? none },
    ...(pullRequest ? [{ icon: GitPullRequest, label: 'Pull request', value: pullSummary(pullRequest, worktree.head) }] : []),
    { icon: Folder, label: 'Folder', value: worktree.path },
    { icon: HardDrive, label: tr('Size', 'Ukuran'), value: bytes.value === null ? '…' : gigabytes(bytes.value) },
    { icon: Pencil, label: tr('Uncommitted', 'Belum di-commit'), value: uncommittedFiles === null ? tr('Cannot be read', 'Tidak bisa dibaca') : uncommittedFiles ? counted(uncommittedFiles, 'file', 'file') : none },
    { icon: Zap, label: tr('Running now', 'Yang sedang jalan'), value: later(({ programs }) => programs.join(', ') || none) },
    { icon: Clock, label: tr('Created', 'Dibuat'), value: later(({ createdAt }) => (createdAt ? ago(createdAt) : unknown)) },
  ]
})

const kinds: Record<ChangedKind, () => string> = { added: () => tr('new', 'baru'), changed: () => tr('changed', 'diubah'), deleted: () => tr('deleted', 'dihapus') }
const localFiles = computed(() => (props.item.localOnlyFiles ?? []).map((text) => {
  const kind = details.value?.localFiles.find(({ path }) => path === text)?.kind
  return { text, note: kind && localNotes[kind]() }
}))
const changed = computed(() => (details.value?.files ?? []).map((file) => ({ text: file.path, note: kinds[file.kind]() })))
const commits = computed(() => (details.value?.commits ?? []).map((commit) => ({ text: commit.subject, note: ago(commit.date) })))

async function attempt(opening: Promise<unknown>) {
  problem.value = await opening.then(() => null, () => tr('It could not be opened. It may have been moved since the scan.', 'Tidak bisa dibuka. Mungkin sudah dipindah sejak dipindai.'))
}
/** On the changes when there are any, or else on the task's last commit. */
function showInGit() {
  const { repo, worktree, uncommittedFiles } = props.item
  openGit(repo, worktree.path)
  git.tab = uncommittedFiles === 0 ? 'history' : 'changes'
  if (uncommittedFiles === 0) selectCommit(worktree.head)
  go('git')
}
</script>

<template>
  <DetailPage :pill="item.worktree.isMain ? tr('Git project', 'Proyek git') : group.title()" :icon="group.icon" :tint="item.worktree.isMain ? 'text-violet bg-violet/12' : group.tint" :title="displayName(item)" :subtitle="subtitle(item)" :statement="statement" :advice="advice" :facts="facts" :problem="problem">
    <template #buttons>
      <template v-if="!isMissing">
        <ActionButton :icon="FolderOpen" @click="attempt(openWorkIn(item.worktree.path, 'folder'))">{{ tr('Show in File Explorer', 'Tampilkan di File Explorer') }}</ActionButton>
        <ActionButton :icon="SquareTerminal" @click="attempt(openWorkIn(item.worktree.path, 'terminal'))">{{ tr('Open in terminal', 'Buka di terminal') }}</ActionButton>
        <ActionButton :icon="GitGraph" @click="showInGit">{{ tr('Commits and changes', 'Commit dan perubahan') }}</ActionButton>
        <OpenInMenu @open="(tool) => attempt(openWith(item.worktree.path, tool))" />
      </template>
      <ActionButton v-if="item.pullRequest" :icon="ArrowUpRight" @click="attempt(openPullRequest(item.pullRequest.url))">{{ tr('Open PR', 'Buka PR') }}</ActionButton>
      <PlanButton v-if="planItem" :item="planItem" />
    </template>
    <ServerList v-if="item.servers.length" :servers="item.servers.map((server) => ({ server, item }))" />
    <DetailList :title="tr('Local files that exist only here', 'File lokal yang hanya ada di sini')" :lines="localFiles" />
    <p v-if="detailsFailed" class="text-[13.5px] text-amber">{{ tr('The commits and files could not be read.', 'Commit dan filenya tidak bisa dibaca.') }}</p>
    <LoaderCircle v-else-if="!details" :size="16" class="animate-spin text-dim" />
    <DetailList :title="tr('Not committed yet', 'Belum di-commit')" :lines="changed" />
    <DetailList :title="item.worktree.isMain ? tr('Latest commits', 'Commit terakhir') : tr('Commits in this task', 'Commit di pekerjaan ini')" :lines="commits" />
  </DetailPage>
</template>
