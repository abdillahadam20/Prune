import { computed, reactive } from 'vue'
import {
  gitBranches, gitCommit, gitCommitFiles, gitCreateBranch, gitHistory, gitPush, gitSwitch, gitUpdate, gitWorkingCopy,
  type CommitDetails, type GitBranch, type GitCommit, type GitCopy, type GitFile, type GitOutcome, type GraphRow, type SignIn,
} from './api'
import { ago, counted, sameFolder, tr } from './language'
import { rescan, state } from './state'
import { folderName } from './wording'

/** One page of the history, as the Mac loads it at once. */
export const PAGE = 300
/** The Mac draws this many diff lines and says how many it left out. */
export const MOST_LINES = 400
/** Projects with more parallel branches than this are cut off at the right. */
export const MOST_LANES = 8

const noLanes: GraphRow = { lane: 0, incoming: [], passing: [], outgoing: [] }

export type GitTask = 'commit' | 'push' | 'update' | 'branch'
export type Notice = { kind: 'done'; text: string } | { kind: 'signIn'; signIn: SignIn } | { kind: 'problem'; text: string; details?: string }

export interface HistoryRow { commit: GitCommit; graph: GraphRow }

export const git = reactive({
  /** The project on screen. Everything else here belongs to it. */
  repo: null as string | null,
  /** The project's own folder or one of its tasks. */
  folder: null as string | null,
  tab: 'changes' as 'changes' | 'history',
  copy: null as GitCopy | null,
  isUnreadable: false,
  isLoadingCopy: false,
  file: null as string | null,
  rows: [] as HistoryRow[],
  hasMore: false,
  limit: PAGE,
  isLoadingHistory: false,
  historyFailed: false,
  commit: null as string | null,
  details: null as CommitDetails | null,
  isLoadingDetails: false,
  detailsFailed: false,
  /** What the folder can be switched to. Empty when git cannot say. */
  branches: [] as GitBranch[],
  running: null as GitTask | null,
  notice: null as Notice | null,
  /** Files the user flipped away from how they start. */
  flipped: new Set<string>(),
  /** Half-written messages, by folder, so they survive a look at another one. */
  drafts: {} as Record<string, { summary: string; body: string }>,
  /** Goes up when an open file has to be drawn again. */
  looks: 0,
})

/** A slow answer must not land on a project the user has left. */
let copyAsk = 0
let historyAsk = 0
let detailsAsk = 0

export async function readCopy() {
  const folder = git.folder
  if (!folder || git.running) return
  const ask = ++copyAsk
  git.isLoadingCopy = true
  const isOld = () => ask !== copyAsk || folder !== git.folder
  try {
    const [copy, branches] = await Promise.all([gitWorkingCopy(folder), gitBranches(folder).catch(() => [])])
    if (isOld()) return
    const old = git.copy
    git.copy = copy
    git.branches = branches
    git.isUnreadable = false
    if (!copy.files.some((file) => file.path === git.file)) git.file = copy.files[0]?.path ?? null
    if (old && (old.head !== copy.head || old.ahead !== copy.ahead || old.behind !== copy.behind)) void readHistory()
  } catch {
    if (isOld()) return
    git.copy = null
    git.branches = []
    git.isUnreadable = true
    git.file = null
  } finally {
    if (ask === copyAsk) git.isLoadingCopy = false
  }
}

export async function readHistory(more = false) {
  const repo = git.repo
  if (!repo) return
  if (more) git.limit += PAGE
  const ask = ++historyAsk
  git.isLoadingHistory = true
  git.historyFailed = false
  try {
    const answer = await gitHistory(repo, git.limit)
    if (ask !== historyAsk || repo !== git.repo) return
    git.rows = answer.commits.map((commit, index) => ({ commit, graph: answer.rows[index] ?? noLanes }))
    git.hasMore = answer.hasMore
    if (!git.commit) selectCommit(answer.commits[0]?.hash ?? null)
  } catch {
    if (ask !== historyAsk || repo !== git.repo) return
    git.rows = []
    git.hasMore = false
    git.historyFailed = true
  } finally {
    if (ask === historyAsk) git.isLoadingHistory = false
  }
}

export async function readDetails() {
  const repo = git.repo
  const hash = git.commit
  if (!repo || !hash) {
    git.details = null
    return
  }
  const ask = ++detailsAsk
  git.isLoadingDetails = true
  git.detailsFailed = false
  git.details = null
  try {
    const details = await gitCommit(repo, hash)
    if (ask !== detailsAsk || repo !== git.repo || hash !== git.commit) return
    git.details = details
  } catch {
    if (ask !== detailsAsk) return
    git.detailsFailed = true
  } finally {
    if (ask === detailsAsk) git.isLoadingDetails = false
  }
}

export function selectCommit(hash: string | null) {
  git.commit = hash
  void readDetails()
}

export function selectFile(path: string | null) {
  git.file = path
}

export function openTab(tab: 'changes' | 'history') {
  git.tab = tab
}

/** Away from every project: the lists have nothing to show. */
export function closeGit() {
  git.repo = null
  git.folder = null
  git.branches = []
  git.notice = null
  git.flipped.clear()
  git.copy = null
  git.file = null
  git.rows = []
  git.hasMore = false
  git.commit = null
  git.details = null
}

/** A project's own folder, or one of its tasks. The history belongs to the project, the rest to the folder. */
export function openGit(repo: string, folder = repo) {
  if (repo !== git.repo) {
    git.repo = repo
    git.rows = []
    git.hasMore = false
    git.limit = PAGE
    git.commit = null
    git.details = null
    git.historyFailed = false
    git.detailsFailed = false
  }
  if (folder !== git.folder) {
    git.folder = folder
    git.copy = null
    git.branches = []
    git.file = null
    git.isUnreadable = false
    git.notice = null
    git.flipped.clear()
  }
  void readCopy()
  void readHistory()
}

/** Files that may hold passwords start unticked. */
export const isTicked = (file: GitFile) => git.flipped.has(file.path) === file.mayHoldSecrets
export const ticked = computed(() => git.copy?.files.filter(isTicked) ?? [])

export function toggleFile(file: GitFile) {
  if (!git.flipped.delete(file.path)) git.flipped.add(file.path)
}

/** Ticks everything harmless, or nothing when all of that is ticked already. */
export function toggleAllFiles() {
  const files = git.copy?.files.filter((file) => !file.mayHoldSecrets) ?? []
  const all = files.every(isTicked)
  for (const file of files) if (all) git.flipped.add(file.path); else git.flipped.delete(file.path)
}

export const draft = computed(() => (git.folder ? (git.drafts[git.folder] ??= { summary: '', body: '' }) : { summary: '', body: '' }))

/** The task that lives in the open folder, or the project itself. */
export const openItem = computed(() => state.work?.items.find((item) => sameFolder(item.worktree.path, git.folder)))

function noticeFor(outcome: GitOutcome, done: string): Notice {
  switch (outcome.kind) {
    case 'done': return { kind: 'done', text: done }
    case 'notSignedIn': return { kind: 'signIn', signIn: outcome.signIn }
    case 'changedMeanwhile': return { kind: 'problem', text: tr('The project changed in the meantime, so nothing was done. Look again and retry.', 'Proyeknya berubah di tengah jalan, jadi tidak ada yang dilakukan. Cek lagi lalu ulangi.') }
    case 'serverIsAhead': return { kind: 'problem', text: tr('Someone pushed to this branch before you. Get updates first, then push again.', 'Ada yang push ke branch ini lebih dulu. Ambil pembaruan dulu, lalu push lagi.') }
    case 'diverged': return { kind: 'problem', text: tr('You and the server both have new commits. Join them in your git app, then come back.', 'Kamu dan server sama-sama punya commit baru. Gabungkan dulu di aplikasi git kamu, lalu kembali ke sini.') }
    case 'wouldLoseCommits': return { kind: 'problem', text: tr('This folder has commits that are on no branch. Create a branch first to keep them.', 'Folder ini punya commit yang belum ada di branch mana pun. Buat branch dulu supaya tidak hilang.') }
    case 'offline': return { kind: 'problem', text: tr('No connection to the server. Check your internet, then try again.', 'Tidak ada koneksi ke server. Cek internet kamu, lalu coba lagi.') }
    case 'timedOut': return { kind: 'problem', text: tr('Git took too long and was stopped. Look at the project before you try again.', 'Git terlalu lama dan dihentikan. Cek proyeknya dulu sebelum mencoba lagi.') }
    case 'failed': return { kind: 'problem', text: tr('Git could not do this:', 'Git tidak bisa melakukannya:'), details: outcome.words.slice(-1500) }
  }
}

async function run(task: GitTask, done: () => string, action: (folder: string, copy: GitCopy) => Promise<GitOutcome>) {
  const { folder, copy } = git
  if (git.running || !folder || !copy) return false
  git.running = task
  git.notice = null
  // A read that is still on its way saw the project as it was before.
  copyAsk++
  git.isLoadingCopy = false
  const outcome = await action(folder, copy).catch((error): GitOutcome => ({ kind: 'failed', words: String(error) }))
  git.running = null
  await readCopy()
  void readHistory()
  git.looks++
  // The answer belongs to the folder it was asked for.
  if (folder === git.folder) git.notice = noticeFor(outcome, done())
  if (outcome.kind === 'done' && task !== 'update') void rescan()
  return outcome.kind === 'done'
}

const onlyHere = () => tr(' It is only on this PC until you push.', ' Baru ada di PC ini sampai kamu push.')

export async function commitTicked() {
  const folder = git.folder
  const branch = git.copy?.branch
  const { summary, body } = draft.value
  const files = ticked.value.map((file) => file.path)
  const isDone = await run('commit', () => tr(`Committed to ${branch}.`, `Sudah di-commit ke ${branch}.`) + onlyHere(), (folder, copy) => gitCommitFiles(folder, copy, files, summary, body))
  if (!isDone || !folder) return
  delete git.drafts[folder]
  if (folder === git.folder) git.flipped.clear()
}

export function push() {
  const target = `${git.copy?.remote}/${git.copy?.branch}`
  return run('push', () => tr(`Pushed to ${target}.`, `Sudah di-push ke ${target}.`), gitPush)
}

export const update = () => run('update', () => tr('Up to date with the server.', 'Sudah sama dengan yang ada di server.'), gitUpdate)

export function switchTo(branch: string) {
  const hasWork = !!git.copy?.files.length
  return run('branch', () => tr(`Switched to ${branch}.`, `Sudah pindah ke ${branch}.`)
    + (hasWork ? tr(' Your uncommitted changes came along.', ' Perubahan yang belum di-commit ikut pindah.') : ''), (folder, copy) => gitSwitch(folder, copy, branch))
}

export function createBranch(text: string) {
  if (!branchName(text)) {
    git.notice = { kind: 'problem', text: tr('Give the branch a name with letters or numbers.', 'Beri nama branch dengan huruf atau angka.') }
    return
  }
  // The core has the last word on the name, so it is read back from the project.
  return run('branch', () => tr(`Created ${git.copy?.branch} and switched to it.`, `Branch ${git.copy?.branch} dibuat dan sedang dipakai.`) + onlyHere(), (folder, copy) => gitCreateBranch(folder, copy, text))
}

/** To show what the core will make of it: "Fix the total" becomes "fix-the-total". */
export const branchName = (text: string) => text.trim().toLowerCase().replace(/\s+/g, '-').replace(/[^\p{L}\p{N}\-_./]/gu, '')
  .replace(/-+/g, '-').replace(/\/+/g, '/').replace(/\.+/g, '.').replace(/^[-./]+|[-./]+$/g, '')

/** Projects, the one with the newest commit first, as the sidebar and the picker list them. */
export const gitRepos = computed(() => {
  const work = state.work
  if (!work) return []
  const newest = new Map<string, number>()
  for (const item of work.items) {
    if (item.lastCommit !== null) newest.set(item.repo, Math.max(newest.get(item.repo) ?? 0, item.lastCommit))
  }
  return [...work.repos].sort((a, b) => (newest.get(b) ?? 0) - (newest.get(a) ?? 0) || a.localeCompare(b))
})

export interface ProjectRow { repo: string; title: string; subtitle: string; note: string | null }
export interface ProjectGroup { title: string; rows: ProjectRow[] }

const parent = (path: string) => path.split(/[\\/]/).slice(0, -1).join('\\')

/** A folder made by a tool, such as `.vscode`, rather than by the user. */
const isFromTool = (repo: string) => repo.split(/[\\/]/).slice(1, -1).some((part) => part.startsWith('.'))

const folded = (text: string) => text.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase()

/** Every word of the query has to appear somewhere in the text. */
export function matches(text: string, query: string) {
  const words = query.split(/\s+/).filter(Boolean)
  const haystack = folded(text)
  return words.every((word) => haystack.includes(folded(word)))
}

/** Worked on lately first, then the rest, then what tools put here. Empty groups are left out. */
export function projectGroups(query: string): ProjectGroup[] {
  const items = state.work?.items ?? []
  const cutoff = Date.now() / 1000 - 30 * 86_400
  const lately: ProjectRow[] = []
  const other: ProjectRow[] = []
  const tools: ProjectRow[] = []
  for (const repo of gitRepos.value) {
    if (!matches(`${folderName(repo)} ${repo}`, query)) continue
    const mine = items.filter((item) => item.repo === repo)
    const dates = mine.flatMap((item) => (item.lastCommit === null ? [] : [item.lastCommit]))
    const newest = dates.length ? Math.max(...dates) : null
    const open = mine.filter((item) => !item.worktree.isMain && item.state.kind !== 'missing').length
    const row: ProjectRow = {
      repo,
      title: folderName(repo),
      subtitle: open > 0 ? counted(open, 'open task', 'pekerjaan terbuka') + ', ' + parent(repo) : parent(repo),
      note: newest === null ? null : ago(newest),
    }
    if (isFromTool(repo)) tools.push(row)
    else if (newest !== null && newest >= cutoff) lately.push(row)
    else other.push(row)
  }
  return [
    { title: tr('Worked on lately', 'Baru dikerjakan'), rows: lately },
    { title: tr('Other projects', 'Proyek lain'), rows: other },
    { title: tr('Installed by tools', 'Dipasang oleh alat'), rows: tools },
  ].filter((group) => group.rows.length > 0)
}
