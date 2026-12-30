<script setup lang="ts">
import { Check, Folder, FolderPlus, GitPullRequest, Layers, LoaderCircle, Lock, Pencil, Undo2 } from 'lucide-vue-next'
import { computed, onUnmounted, ref, watch } from 'vue'
import type { Category, WorkItem } from '../api'
import { browser, contentsOf } from '../browser'
import { color } from '../colors'
import FolderPage from '../components/folders/FolderPage.vue'
import PlacesList from '../components/folders/PlacesList.vue'
import GroupHeader from '../components/GroupHeader.vue'
import ScanButton from '../components/ScanButton.vue'
import ScreenHeader from '../components/ScreenHeader.vue'
import SidePanel from '../components/SidePanel.vue'
import SplitView from '../components/SplitView.vue'
import ToolCards from '../components/ToolCards.vue'
import ChosenFolders from '../components/work/ChosenFolders.vue'
import FolderRows from '../components/work/FolderRows.vue'
import PlanTick from '../components/work/PlanTick.vue'
import PullList from '../components/work/PullList.vue'
import PullNotice from '../components/work/PullNotice.vue'
import ServerList from '../components/work/ServerList.vue'
import SearchScope from '../components/work/SearchScope.vue'
import WorkDetail from '../components/work/WorkDetail.vue'
import WorkFolders from '../components/work/WorkFolders.vue'
import WorkRow from '../components/work/WorkRow.vue'
import { byKind, bytesOf, kinds } from '../files'
import { progress, progresses } from '../folders'
import { ago, counted, gigabytes, tr } from '../language'
import { openGit } from '../git'
import { pulls, setPulls } from '../pulls'
import { allFolders as folders, checkWork, chooseMore, go, openWork, openWorkPage, planItemOf, planItems, projectsOnMergedBranch, rescan, shownServers, shownWork, state, total, type WorkFilter } from '../state'
import { displayName, groups, reason, removalBlocker, subtitle } from '../wording'

const hasChosen = computed(() => state.chosenRoots.length > 0)
const choosingFailed = ref(false)
const choose = () => chooseMore().then(() => { choosingFailed.value = false }, () => { choosingFailed.value = true })
const finishedFolders = computed(() => folders.value.filter((folder) => progress(folder) === 'finished'))
const openFolders = computed(() => folders.value.filter((folder) => progress(folder) !== 'finished'))

/** A task, or a project in a chosen folder. */
const openedTask = computed(() => state.work?.items.find((item) => item.worktree.path === state.openedWork))
const openedFolder = computed(() => browser.path.at(-1))
// A page whose work was deleted, or is not in the newest scan, gives way to the list.
watch(openedTask, (task) => { if (state.work && !task) state.openedWork = null })

const title = computed(() => {
  if (!state.work) return tr('Work', 'Pekerjaan')
  if (!openWork.value.length && !state.searchesHome && !hasChosen.value) return tr('No folder chosen', 'Belum ada folder')
  if (!openWork.value.length && hasChosen.value) return tr('Your folders', 'Folder pilihanmu')
  if (!openWork.value.length) return folders.value.length ? tr('What you worked on lately', 'Yang baru kamu kerjakan') : tr('No open work', 'Tidak ada pekerjaan terbuka')
  const projects = new Set(openWork.value.map((item) => item.repo)).size
  return counted(openWork.value.length, 'open task', 'pekerjaan terbuka') + tr(' in ', ' di ') + counted(projects, 'project', 'proyek')
})
const about = computed(() => state.work && !openWork.value.length && hasChosen.value ? tr('Projects and folders in the places you chose.', 'Proyek dan folder di tempat yang kamu pilih.') : state.work && !openWork.value.length ? tr('Folders and files you changed in the last 30 days.', 'Folder dan file yang kamu ubah dalam 30 hari terakhir.')
  : tr('Each task is a copy of a project (a git worktree) opened for one job.', 'Tiap pekerjaan adalah salinan proyek yang dibuka untuk satu tugas.'))
const filter = computed({ get: () => state.workFilter, set: (value) => { state.workFilter = value } })
const of = (category: Category) => shownWork.value.filter((item) => item.category === category)
const cards = computed(() => [
  { id: 'all' as WorkFilter, icon: Layers, title: tr('All', 'Semua'), note: tr('tasks and folders', 'pekerjaan dan folder'), count: shownWork.value.length + (state.workFolder ? 0 : folders.value.length) },
  { id: 'active' as WorkFilter, icon: Pencil, title: tr('In progress', 'Dikerjakan'), note: tr('still open', 'masih terbuka'), count: of('active').length },
  { id: 'needsCheck' as WorkFilter, icon: Lock, title: tr('Needs a look', 'Perlu dicek'), note: tr('check these first', 'cek sebelum dihapus'), count: of('needsCheck').length },
  { id: 'done' as WorkFilter, icon: Check, title: tr('Finished', 'Selesai'), note: tr('safe to delete', 'aman dihapus'), count: of('done').length },
  { id: 'folders' as WorkFilter, icon: Folder, title: tr('Folders', 'Folder'), note: tr('look inside, tidy up', 'lihat dan rapikan isinya'), tour: 'folders', count: state.work?.places.length ?? 0 },
  ...(pulls.isOn ? [{ id: 'pulls' as WorkFilter, icon: GitPullRequest, title: tr('Pull requests', 'Pull request'), note: tr('from GitHub', 'dari GitHub'), count: pulls.own?.length ?? null }] : []),
].map(({ count, ...card }) => ({ ...card, value: count === null ? undefined : String(count), isEnabled: count !== 0 })))
watch(cards, (now) => { if (!state.work) return; if (!now.find((card) => card.id === filter.value)?.isEnabled) filter.value = 'all' })
const notes: Record<Category, () => string> = {
  active: () => tr('A program is using it, or it holds new work that is not merged yet.', 'Sedang dipakai program, atau ada pekerjaan baru yang belum digabung.'),
  needsCheck: () => tr('Merged but still holding files of its own, left empty, or untouched for 30 days.', 'Sudah digabung tapi masih menyimpan file sendiri, dibiarkan kosong, atau 30 hari tidak disentuh.'),
  done: () => tr('Everything is in the main version, and nothing exists only here.', 'Semuanya sudah ada di versi utama, dan tidak ada yang cuma ada di sini.'),
}
const lists = computed(() => (['active', 'needsCheck', 'done'] as Category[])
  .filter((category) => filter.value === 'all' || filter.value === category)
  .map((category) => ({ category, ...groups[category], items: of(category) }))
  .filter((list) => list.items.length))

/** Turns "just now" into "1 minute ago" while the screen stays open. */
const now = ref(Date.now() / 1000)
const clock = setInterval(() => { now.value = Date.now() / 1000 }, 20_000)
onUnmounted(() => clearInterval(clock))
const checked = computed(() => state.checkedAt === null ? '' : now.value - state.checkedAt < 60 ? tr(', checked just now', ', baru saja dicek') : tr(', checked ', ', dicek ') + ago(state.checkedAt))
const remark = (category: Category, count: number) => (category === 'done' ? tr('ticked ones are in the plan', 'yang dicentang masuk rencana') : counted(count, 'task', 'pekerjaan')) + (category === lists.value[0]?.category ? checked.value : '')
const showsServers = computed(() => shownServers.value.length > 0 && (filter.value === 'all' || filter.value === 'active'))

/** What is ticked here, biggest first and fading out. */
const panel = computed(() => {
  const picked = planItems.value.filter((item) => item.work || item.isOpenTask).sort((a, b) => b.bytes - a.bytes)
  const unfinished = picked.filter((item) => item.work && item.isOpenTask).length
  const loose = picked.filter((item) => item.folder || item.file).length
  const finished = picked.length - unfinished - loose
  const parts = picked.slice(0, 5).map((item, index) => ({ name: item.name, bytes: item.bytes, color: color(item.isOpenTask ? 'blue' : 'green', Math.max(1 - index * 0.22, 0.25)) }))
  const rest = total(picked.slice(5))
  if (rest) parts.push({ name: tr('Others', 'Lainnya'), bytes: rest, color: color('faint') })
  const said = [...(unfinished ? [`${unfinished} ${tr('not finished', 'belum selesai')}`] : []), ...(finished ? [`${finished} ${tr('finished', 'sudah selesai')}`] : []), ...(loose ? [counted(loose, 'file or folder', 'file atau folder').replace('file or folders', 'files or folders')] : [])]
  return {
    headline: gigabytes(total(picked)),
    caption: (said.length > 2 ? `${said[0]}, ${said.slice(1).join(tr(' and ', ' dan '))}` : said.join(tr(' and ', ' dan '))) || tr('Nothing ticked yet', 'Belum ada yang dicentang'),
    bar: parts.length ? parts.map(({ bytes, color }) => ({ share: bytes, color })) : [{ share: 1, color: color('track') }],
    lines: parts.map(({ name, bytes, color }) => ({ name, color, value: gigabytes(bytes) })),
    note: unfinished ? tr('Branches of unfinished work are kept. You choose next: the Recycle Bin, or delete for good.', 'Branch pekerjaan yang belum selesai tetap disimpan. Nanti kamu pilih: ke Recycle Bin atau hapus permanen.')
      : loose ? tr('You choose next: the Recycle Bin, or delete for good.', 'Nanti kamu pilih: ke Recycle Bin atau hapus permanen.')
      : tr('Only copies of merged work start ticked.', 'Yang tercentang otomatis hanya salinan yang sudah digabung.'),
  }
})

const sizeOf = (item: WorkItem) => {
  const found = state.cleanable?.worktrees.find(({ path }) => path === item.worktree.path)
  return found ? gigabytes(found.bytes) : ''
}
const blocker = (item: WorkItem) => (item.category === 'done' ? null : removalBlocker(item))
function showInGit({ repo, worktree }: WorkItem) { openGit(repo, worktree.path); go('git') }
const hasNoPlace = computed(() => !state.searchesHome && !hasChosen.value)
const isEmpty = computed(() => !openWork.value.length && !folders.value.length && !hasChosen.value && !projectsOnMergedBranch.value.length)
/** What all folders to look through hold together. */
const placesPanel = computed(() => {
  const entries = (state.work?.places ?? []).flatMap((place) => contentsOf(place)?.entries ?? [])
  const parts = byKind(entries).sort((a, b) => b.bytes - a.bytes)
  return {
    headline: gigabytes(bytesOf(entries)), caption: counted(entries.length, 'item', 'file dan folder'),
    bar: parts.map(({ kind, bytes }) => ({ share: bytes, color: color(kinds[kind].tint) })),
    lines: parts.map(({ kind, bytes }) => ({ name: kinds[kind].title(), color: color(kinds[kind].tint), value: gigabytes(bytes) })),
  }
})
const showsPulls = computed(() => filter.value === 'all' || filter.value === 'pulls')
/** They belong to no project, so not to a picked folder either. */
const showsFolders = computed(() => filter.value === 'all' && !state.workFolder)
</script>

<template>
  <WorkDetail v-if="openedTask" :item="openedTask" />
  <FolderPage v-else-if="openedFolder" :key="openedFolder" :folder="openedFolder" />
  <template v-else>
    <ScreenHeader :title="title" :subtitle="about">
      <button type="button" class="flex h-8 items-center gap-1.5 rounded-lg border border-line px-3 text-[13px] font-medium hover:bg-rail disabled:opacity-45" :disabled="state.isRunningPlan" @click="choose"><FolderPlus :size="14" />{{ tr('Choose folder', 'Pilih folder') }}</button>
      <button v-if="state.work?.hasGithub || pulls.isOn" type="button" :aria-pressed="pulls.isOn" :disabled="pulls.isLoading || state.isRunningPlan" class="flex h-8 items-center gap-1.5 rounded-lg border px-3 text-[13px] font-medium disabled:opacity-45"
        :class="pulls.isOn ? 'border-transparent bg-accent/12 text-accent' : 'border-line hover:bg-rail'"
        :title="pulls.isOn ? tr('Pull requests are shown. Click to turn off.', 'Status pull request ditampilkan. Klik untuk mematikan.') : tr('Show pull requests from GitHub. This uses the internet.', 'Tampilkan status pull request dari GitHub. Ini memakai internet.')" @click="setPulls(!pulls.isOn)">
        <component :is="pulls.isLoading ? LoaderCircle : GitPullRequest" :size="14" :class="{ 'animate-spin': pulls.isLoading }" />{{ tr('Pull requests', 'Pull request') }}
      </button>
      <ScanButton :is-busy="state.scanStep !== null" @scan="rescan" />
    </ScreenHeader>
    <p v-if="choosingFailed" role="alert" class="mb-6 text-amber">{{ tr('The window for choosing folders did not open. Try again.', 'Jendela untuk memilih folder tidak terbuka. Coba lagi.') }}</p>
    <p v-if="state.scanFailed" class="mb-6 text-amber">{{ tr('The scan did not finish. Try again.', 'Pemindaian tidak selesai. Coba lagi.') }}</p>
    <p v-else-if="!state.work" class="text-dim">{{ tr('Looking for your projects…', 'Mencari pekerjaan kamu…') }}</p>
    <template v-if="state.work && hasNoPlace">
      <p class="mb-4 text-dim">{{ tr('No folder is chosen, so there is nothing to show. Choose one above.', 'Belum ada folder yang dipilih, jadi belum ada yang bisa ditampilkan. Pilih dulu di atas.') }}</p>
      <SearchScope />
    </template>
    <template v-else-if="state.work">
      <ToolCards v-model="filter" :cards="cards" class="mb-6" />
      <WorkFolders v-if="filter !== 'folders' && filter !== 'pulls'" />
      <SplitView>
        <template v-if="showsPulls"><PullNotice /><PullList /></template>
        <ServerList v-if="showsServers" :servers="shownServers" />
        <section v-for="list in lists" :key="list.category" class="mb-8">
          <GroupHeader :title="list.title()" :remark="remark(list.category, list.items.length)" :note="notes[list.category]()" can-refresh :is-refreshing="state.isScanning" @refresh="checkWork" />
          <WorkRow v-for="item in list.items" :key="item.worktree.path" :icon="list.icon" :tint="list.tint" :title="displayName(item)" :subtitle="subtitle(item, false)" :place="item.worktree.path" :reason="reason(item)" :size="sizeOf(item)" :hint="item.worktree.path" @open="openWorkPage(item.worktree.path)">
            <template #tick><PlanTick :item="planItemOf(item)" :name="displayName(item)" :blocker="blocker(item)" /></template>
          </WorkRow>
        </section>
        <section v-if="filter === 'all' && projectsOnMergedBranch.length" class="mb-8">
          <GroupHeader :title="tr('Projects on a merged branch', 'Proyek di branch yang sudah digabung')" :remark="counted(projectsOnMergedBranch.length, 'project', 'proyek')" :note="tr('The work on this branch is in the main version, but the project folder is still on it. Click one to switch branches in Git. Nothing here is deleted.', 'Pekerjaan di branch ini sudah masuk versi utama, tapi folder proyeknya masih di branch itu. Klik untuk pindah branch di Git. Tidak ada yang dihapus di sini.')" />
          <WorkRow v-for="item in projectsOnMergedBranch" :key="item.worktree.path" :icon="Undo2" tint="text-violet bg-violet/12" :title="displayName(item)" :subtitle="subtitle(item)" :place="item.worktree.path" :reason="reason(item)" :hint="item.worktree.path" @open="showInGit(item)" />
        </section>
        <PlacesList v-if="filter === 'folders'" @add="choose" />
        <p v-if="filter === 'all' && isEmpty" class="max-w-[520px] text-dim">{{ tr('Nothing changed in Desktop, Documents or Downloads in the last 30 days, and no git project has an open worktree. Click Folders to look through them, or choose another folder above.', 'Tidak ada yang berubah di Desktop, Documents, atau Downloads dalam 30 hari terakhir, dan tidak ada proyek git yang punya worktree terbuka. Klik kartu Folder untuk melihat isinya, atau pilih folder lain di atas.') }}</p>
        <ChosenFolders v-if="showsFolders && hasChosen" />
        <template v-else-if="showsFolders">
          <FolderRows :title="tr('Folders that changed lately', 'Folder yang baru berubah')" :remark="tr('last 30 days', '30 hari terakhir')" :note="tr('Folders in Desktop, Documents and Downloads with files that changed lately. Prune cannot know which ones you still need, so nothing is ticked. Click one to look inside or mark it as finished.', 'Folder di Desktop, Documents, dan Downloads yang isinya baru berubah. Prune tidak tahu mana yang masih kamu butuhkan, jadi tidak ada yang dicentang. Klik satu untuk melihat isinya atau menandainya selesai.')" :folders="openFolders" />
          <FolderRows :title="tr('Finished', 'Selesai')" :remark="counted(finishedFolders.length, 'folder', 'folder')" :note="progresses.finished.note()" :folders="finishedFolders" />
        </template>
        <template #panel><SidePanel v-if="filter === 'folders'" :title="tr('In all these folders', 'Isi semua folder')" v-bind="placesPanel" /><SidePanel v-else :title="tr('What you picked', 'Yang kamu pilih')" v-bind="panel" /></template>
      </SplitView>
    </template>
  </template>
</template>
