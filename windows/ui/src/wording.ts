import { Check, GitBranch, GitGraph, Grid2x2, House, Lock, MemoryStick, PackageX, Trash2 } from 'lucide-vue-next'
import type { Component } from 'vue'
import type { Category, Outcome, Reason, WorkItem } from './api'
import { ago, counted, tr } from './language'
import { pullSummary } from './pulls'
import type { Section } from './state'

export const sections: Record<Section, { title: () => string; icon: Component }> = {
  overview: { title: () => tr('Home', 'Beranda'), icon: House },
  clean: { title: () => tr('Clean', 'Bersihkan'), icon: Trash2 },
  optimize: { title: () => tr('Optimize', 'Optimalkan'), icon: MemoryStick },
  uninstall: { title: () => 'Uninstall', icon: PackageX },
  disk: { title: () => tr('Disk map', 'Jelajah disk'), icon: Grid2x2 },
  work: { title: () => tr('Work', 'Pekerjaan'), icon: GitBranch },
  git: { title: () => 'Git', icon: GitGraph },
}

export const folderName = (path: string) => path.split(/[\\/]/).filter(Boolean).pop() ?? path

/** "fix/invoice-total" reads as "Invoice total". */
export function displayName(item: WorkItem) {
  if (item.worktree.isMain) return folderName(item.repo)
  const words = (item.worktree.branch?.split('/').pop() ?? folderName(item.worktree.path)).replace(/[-_]/g, ' ')
  return words.charAt(0).toUpperCase() + words.slice(1)
}

export const subtitle = (item: WorkItem) =>
  (item.worktree.isMain ? item.worktree.branch ?? tr('no branch', 'tanpa branch') : folderName(item.repo)) + (item.lastCommit ? tr(', last commit ', ', commit terakhir ') + ago(item.lastCommit) : '')

export const groups: Record<Category, { title: () => string; icon: typeof Check; tint: string }> = {
  active: { title: () => tr('In progress', 'Sedang dikerjakan'), icon: GitBranch, tint: 'text-blue bg-blue/12' },
  done: { title: () => tr('Finished, safe to delete', 'Selesai, aman dihapus'), icon: Check, tint: 'text-green bg-green/12' },
  needsCheck: { title: () => tr('Needs a look', 'Perlu dicek dulu'), icon: Lock, tint: 'text-amber bg-amber/12' },
}

/** Merged on GitHub in a way git cannot see, such as a squash. The last commit here must be the one GitHub merged. */
export const isMergedOnGitHub = ({ state, worktree, pullRequest }: WorkItem) =>
  state.kind === 'unmerged' && !!pullRequest?.isInMain && pullRequest.head !== '' && pullRequest.head === worktree.head

/** Null when the user may pick it by hand. */
export function removalBlocker(item: WorkItem): string | null {
  if (item.worktree.isMain) return tr('This is the project itself', 'Ini proyeknya sendiri')
  if (item.runningProgram) return tr(`Close ${item.runningProgram} first`, `Tutup dulu ${item.runningProgram}`)
  if (item.worktree.isLocked) return tr('Locked with git worktree lock', 'Dikunci dengan git worktree lock')
  return item.state.kind === 'missing' ? tr('The folder is gone', 'Foldernya sudah tidak ada') : null
}

export function reason(item: WorkItem): string {
  const files = item.uncommittedFiles
  const unsaved = files === null ? tr('changes cannot be read', 'perubahan tidak bisa dibaca')
    : files > 0 ? counted(files, 'uncommitted file', 'file belum disimpan') : null
  const isStale = item.category === 'needsCheck'
  if (item.runningProgram) return tr('In use by ', 'Sedang dipakai ') + item.runningProgram
  if (item.pullRequest && isMergedOnGitHub(item)) {
    const merged = `PR #${item.pullRequest.number}${tr(' merged', ' sudah digabung')}`
    if (unsaved) return `${merged}, ${unsaved}`
    if (item.localOnlyFiles?.length !== 0) return merged + tr(', local files not copied', ', file lokal belum disalin')
    return item.worktree.isLocked ? merged + tr(', but locked', ', tapi dikunci') : merged
  }
  switch (item.state.kind) {
    case 'missing': return tr('The folder is gone', 'Foldernya sudah tidak ada')
    case 'main': return unsaved ?? tr('Everything is committed', 'Semua sudah di-commit')
    case 'noCommits': return unsaved ?? tr('Just made, no changes yet', 'Baru dibuat, belum ada perubahan')
    case 'detached': return isStale ? tr('Not on any branch, untouched for long', 'Tidak di branch mana pun, lama tidak disentuh') : tr('Not on any branch', 'Tidak di branch mana pun')
    case 'merged': {
      if (unsaved) return tr(`Merged, ${unsaved}`, `Sudah digabung, ${unsaved}`)
      if (item.worktree.isLocked) return tr('Merged, but locked', 'Sudah digabung, tapi dikunci')
      if (!item.localOnlyFiles) return tr('Merged, local files cannot be read', 'Sudah digabung, file lokal tidak bisa dibaca')
      const [first, ...rest] = item.localOnlyFiles
      if (!first) return tr('Merged into the main version', 'Sudah digabung ke versi utama')
      return tr('Local files not copied: ', 'File lokal belum disalin: ') + first + (rest.length ? tr(` and ${rest.length} more`, ` dan ${rest.length} lagi`) : '')
    }
    case 'unmerged':
      if (isStale) return tr('Not merged, untouched for long', 'Belum digabung, lama tidak disentuh')
      if (unsaved) return unsaved
      if (item.pullRequest) return pullSummary(item.pullRequest, item.worktree.head)
      return item.state.ahead === null ? tr('Not merged', 'Belum digabung') : counted(item.state.ahead, 'change', 'perubahan') + tr(' not merged', ' belum digabung')
  }
}

const reasons: Record<Reason, () => string> = {
  alreadyGone: () => tr('Already gone', 'Sudah tidak ada'),
  programsUnknown: () => tr('Could not check which programs are open, so nothing was touched', 'Tidak bisa memeriksa program yang terbuka, jadi tidak disentuh'),
  changedSinceScan: () => tr('Changed since the scan, so it was kept', 'Berubah sejak dipindai, jadi tidak dihapus'),
  inUseOrEmpty: () => tr('In use or already empty', 'Sedang dipakai atau sudah kosong'),
  filesOpen: () => tr('A file in it is still open in another program, so it was kept', 'Ada file yang masih dibuka program lain, jadi tidak dihapus'),
  gitRefused: () => tr('Git refused to delete it', 'Git menolak menghapusnya'),
  notPermitted: () => tr('Windows did not allow it', 'Windows tidak mengizinkan'),
  alreadyClosed: () => tr('Already closed', 'Sudah tertutup'),
  offLimits: () => tr('Prune cannot do this', 'Tidak bisa dilakukan Prune'),
  programRunning: () => tr('A program is running in it, so it stays open', 'Ada program berjalan di dalamnya, jadi tidak ditutup'),
  notResponding: () => tr('The app cannot be asked to close', 'App-nya tidak bisa diminta menutup'),
  stillRunning: () => tr('Still running. Close it first, then try again', 'Masih berjalan. Tutup dulu, lalu coba lagi'),
  notRemoved: () => tr('Its uninstaller ended without removing it, so nothing else was touched', 'Uninstaller-nya selesai tanpa menghapus app ini, jadi yang lain tidak disentuh'),
  notStarted: () => tr('Its uninstaller did not start', 'Uninstaller-nya tidak bisa dijalankan'),
  twinGone: () => tr('The file it is a copy of is gone or changed, so this one was kept', 'File kembarannya sudah tidak ada atau berubah, jadi yang ini tidak dihapus'),
  dockerClosed: () => tr('Docker is not running', 'Docker sedang tidak jalan'),
  dockerRefused: () => tr('Docker kept it, maybe because it is in use', 'Docker tidak menghapusnya, mungkin karena sedang dipakai'),
  stillOpen: () => tr('Still open, it may be waiting for your answer', 'Masih terbuka, mungkin menunggu jawaban kamu'),
}

export function remark(outcome: Outcome): string | null {
  if (outcome.kind !== 'done') return reasons[outcome.reason]()
  if (!outcome.note) return null
  if (outcome.note.kind === 'branchKept') return tr('Git kept the branch', 'Branch-nya disimpan oleh git')
  if (outcome.note.kind === 'insideDocker') return tr('Free inside Docker. Windows may get the room back later, or not until Docker shrinks its disk file', 'Sudah kosong di Docker. Ruangnya bisa jadi baru kembali ke Windows setelah Docker mengecilkan file disk-nya')
  const { kind, count } = outcome.note
  if (kind === 'helpersRunning') return tr(count === 1 ? 'Closed, but 1 part of it still runs in the background, so its memory is still in use' : `Closed, but ${count} parts of it still run in the background, so their memory is still in use`, `Sudah ditutup, tapi ${count} bagiannya masih jalan di belakang, jadi memorinya masih dipakai`)
  if (kind === 'leftoversMoved') return tr('Its leftover files are in the Recycle Bin', 'Sisa filenya ada di Recycle Bin')
  if (kind === 'leftoversKept') return counted(count, 'leftover folder', 'folder sisa') + tr(' could not be moved', ' tidak bisa dipindahkan')
  return counted(count, 'item', 'item') + tr(' still in use, kept', ' masih dipakai, tidak dihapus')
}
