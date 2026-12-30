import { Check, GitBranch, GitGraph, Grid2x2, House, Lock, MemoryStick, PackageX, Trash2 } from 'lucide-vue-next'
import type { Component } from 'vue'
import type { Category, DockerThing, LocalKind, Outcome, Reason, RunningServer, WorkItem } from './api'
import { ago, counted, tr } from './language'
import { pullSummary } from './pulls'
import type { Section } from './state'
import { isLinux } from './system'

export const sections: Record<Section, { title: () => string; icon: Component }> = {
  overview: { title: () => tr('Home', 'Beranda'), icon: House },
  clean: { title: () => tr('Clean', 'Bersihkan'), icon: Trash2 },
  optimize: { title: () => tr('Optimize', 'Optimalkan'), icon: MemoryStick },
  // On Linux Prune only shows them.
  uninstall: { title: () => isLinux ? tr('Apps', 'Aplikasi') : 'Uninstall', icon: PackageX },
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

/** The title is the branch, and people look for the folder they see in File Explorer. */
const folderPart = ({ repo, worktree }: WorkItem) =>
  worktree.isMain || !worktree.branch || folderName(worktree.path) === folderName(repo) ? '' : `, folder ${folderName(worktree.path)}`

export const subtitle = (item: WorkItem, namesFolder = true) =>
  (item.worktree.isMain ? item.worktree.branch ?? tr('no branch', 'tanpa branch') : folderName(item.repo)) + (namesFolder ? folderPart(item) : '') + (item.lastCommit ? tr(', last commit ', ', commit terakhir ') + ago(item.lastCommit) : '')

export const groups: Record<Category, { title: () => string; icon: typeof Check; tint: string }> = {
  active: { title: () => tr('In progress', 'Sedang dikerjakan'), icon: GitBranch, tint: 'text-blue bg-blue/12' },
  done: { title: () => tr('Finished, safe to delete', 'Selesai, aman dihapus'), icon: Check, tint: 'text-green bg-green/12' },
  needsCheck: { title: () => tr('Needs a look', 'Perlu dicek dulu'), icon: Lock, tint: 'text-amber bg-amber/12' },
}

/** Merged on GitHub in a way git cannot see, such as a squash. The last commit here must be the one GitHub merged. */
export const isMergedOnGitHub = ({ state, worktree, pullRequest }: WorkItem) =>
  state.kind === 'unmerged' && !!pullRequest?.isInMain && pullRequest.head !== '' && pullRequest.head === worktree.head

/** Without a branch, but GitHub merged the branch that holds the same commits. */
const isDetachedMergedOnGitHub = (item: WorkItem) => item.state.kind === 'detached' && isMergedPull(item)
export const isDetachedInMain = (item: WorkItem) => item.state.kind === 'detached' && (item.holder?.kind === 'main' || isDetachedMergedOnGitHub(item))

const isMergedPull = ({ worktree, pullRequest }: WorkItem) => !!pullRequest?.isInMain && pullRequest.head !== '' && pullRequest.head === worktree.head
/** The project's own folder, still on a branch that is merged. The name of the main branch it can go back to. */
export function branchToReturnTo(item: WorkItem): string | null {
  if (!item.worktree.isMain) return null
  if (item.ownBranch?.kind === 'merged') return item.ownBranch.into.replace(/^origin\//, '')
  return item.ownBranch?.kind === 'unmerged' && isMergedPull(item) ? item.pullRequest!.base : null
}

export const portText = ({ ports }: RunningServer) => `port ${ports.join(', ')}`

/** A volume nobody named has 64 letters and numbers for a name. */
export const thingName = ({ kind, name }: DockerThing) => kind === 'volume' && name.length === 64
  ? tr('Volume without a name, ', 'Volume tanpa nama, ') + name.slice(0, 8) : name || tr('Without a name', 'Tanpa nama')

export const localNotes: Record<LocalKind, () => string> = {
  rebuilt: () => tr('Build files, made again when needed', 'Hasil build, dibuat lagi saat dibutuhkan'),
  settings: () => tr('Settings, may hold passwords', 'Pengaturan, bisa berisi password'),
  key: () => tr('Key or certificate, keep a copy', 'Kunci atau sertifikat, simpan salinannya'),
  database: () => tr('Database, may hold your data', 'Database, bisa berisi datamu'),
  tool: () => tr('Settings of an editor or AI tool', 'Pengaturan editor atau AI'),
  unknown: () => tr('Not known to Prune, look inside first', 'Prune tidak mengenalnya, cek dulu isinya'),
}

const isLeftEmpty = (item: WorkItem) => item.category === 'needsCheck' && item.state.kind === 'noCommits' && item.uncommittedFiles === 0 && item.createdAt !== null
  && Date.now() / 1000 - item.createdAt > 3 * 86_400
const hasNothingOwn = (item: WorkItem) => item.localOnlyFiles?.length === 0

/** What to say about a task that main already has everything of. Null for any other. */
export function leftoverAdvice(item: WorkItem): string | null {
  if (item.hasOnlyMainFiles && hasNothingOwn(item)) return tr('Every uncommitted file here was in the main version exactly like this, so git still has it. Prune does not tick it for you. Add it to the plan if it may go.', 'Semua file yang belum di-commit di sini pernah ada di versi utama persis seperti ini, jadi git masih menyimpannya. Prune tidak mencentangnya sendiri. Masukkan ke rencana kalau boleh dihapus.')
  if (!isLeftEmpty(item)) return null
  return hasNothingOwn(item) ? tr('Nobody committed or changed anything here. Add it to the plan if you no longer need it.', 'Belum ada commit atau perubahan di sini. Masukkan ke rencana kalau sudah tidak dibutuhkan.')
    : tr('Nobody committed anything here, but the files below exist only in this folder. Copy what you need first.', 'Belum ada commit di sini, tapi file di bawah ini hanya ada di folder ini. Salin dulu yang kamu butuhkan.')
}

/** Null when the user may pick it by hand. */
export function removalBlocker(item: WorkItem): string | null {
  if (item.worktree.isMain) return tr('This is the project itself', 'Ini proyeknya sendiri')
  if (item.servers[0]) return tr(`Stop the server on ${portText(item.servers[0])} first`, `Hentikan dulu server di ${portText(item.servers[0])}`)
  if (item.runningProgram) return tr(`Close ${item.runningProgram} first`, `Tutup dulu ${item.runningProgram}`)
  if (item.worktree.isLocked) return tr('Locked with git worktree lock', 'Dikunci dengan git worktree lock')
  return item.state.kind === 'missing' ? tr('The folder is gone', 'Foldernya sudah tidak ada') : null
}

export function reason(item: WorkItem): string {
  const files = item.uncommittedFiles
  const unsaved = files === null ? tr('changes cannot be read', 'perubahan tidak bisa dibaca')
    : files > 0 ? counted(files, 'uncommitted file', 'file belum di-commit') : null
  const isStale = item.category === 'needsCheck'
  const use = item.servers[0] ? tr('server on ', 'server jalan di ') + portText(item.servers[0]) : item.runningProgram ? tr('in use by ', 'dipakai ') + item.runningProgram : null
  // Both, because work that is not committed matters more than who has the folder open.
  if (use) return unsaved ? `${unsaved}, ${use}` : use.charAt(0).toUpperCase() + use.slice(1)
  if (item.hasOnlyMainFiles && unsaved) return unsaved + tr(', all already in the main version', ', semuanya sudah ada di versi utama')
  if (item.pullRequest && isMergedOnGitHub(item)) {
    const merged = `PR #${item.pullRequest.number}${tr(' merged', ' sudah digabung')}`
    if (unsaved) return `${merged}, ${unsaved}`
    if (item.localOnlyFiles?.length !== 0) return merged + tr(', local files not copied', ', file lokal belum disalin')
    return item.worktree.isLocked ? merged + tr(', but locked', ', tapi dikunci') : merged
  }
  switch (item.state.kind) {
    case 'missing': return tr('The folder is gone', 'Foldernya sudah tidak ada')
    case 'main': {
      const back = branchToReturnTo(item)
      if (back) return (item.pullRequest && isMergedPull(item) ? `PR #${item.pullRequest.number}${tr(' merged', ' sudah digabung')}` : tr('Branch merged', 'Branch sudah digabung'))
        + (unsaved ? `, ${unsaved}` : tr(`, you can switch to ${back}`, `, bisa pindah ke ${back}`))
      return unsaved ?? tr('Everything is committed', 'Semua sudah di-commit')
    }
    case 'noCommits':
      if (isLeftEmpty(item)) return tr('Empty, made ', 'Kosong, dibuat ') + ago(item.createdAt!) + (hasNothingOwn(item) ? '' : tr(', with local files', ', ada file lokal'))
      return unsaved ?? tr('Just made, no changes yet', 'Baru dibuat, belum ada perubahan')
    case 'detached': {
      const more = unsaved ? `, ${unsaved}` : ''
      if (item.pullRequest && isDetachedMergedOnGitHub(item)) return `PR #${item.pullRequest.number}${tr(' merged', ' sudah digabung')}${more}`
      if (item.holder?.kind === 'main') return tr('Everything committed is in the main version', 'Semua commit-nya sudah ada di versi utama') + more
      if (item.holder) return tr('Same commits as branch ', 'Commit-nya sama dengan branch ') + item.holder.name + more
      return tr('Not on any branch', 'Tidak di branch mana pun') + (!unsaved && isStale ? tr(', untouched for long', ', lama tidak disentuh') : more)
    }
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
  // On Linux Docker keeps its files in plain folders, so the room is back at once.
  if (outcome.note.kind === 'insideDocker') return isLinux ? '' : tr('Free inside Docker. Windows may get the room back later, or not until Docker shrinks its disk file', 'Sudah kosong di Docker. Ruangnya bisa jadi baru kembali ke Windows setelah Docker mengecilkan file disk-nya')
  const { kind, count } = outcome.note
  if (kind === 'helpersRunning') return tr(count === 1 ? 'Closed, but 1 part of it still runs in the background, so its memory is still in use' : `Closed, but ${count} parts of it still run in the background, so their memory is still in use`, `Sudah ditutup, tapi ${count} bagiannya masih jalan di belakang, jadi memorinya masih dipakai`)
  if (kind === 'leftoversMoved') return tr('Its leftover files are in the Recycle Bin', 'Sisa filenya ada di Recycle Bin')
  if (kind === 'leftoversKept') return counted(count, 'leftover folder', 'folder sisa') + tr(' could not be moved', ' tidak bisa dipindahkan')
  return counted(count, 'item', 'item') + tr(' still in use, kept', ' masih dipakai, tidak dihapus')
}
