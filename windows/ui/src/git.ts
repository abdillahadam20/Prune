import { computed, reactive } from 'vue'
import { gitCommit, gitHistory, gitWorkingCopy, type CommitDetails, type GitCommit, type GitCopy, type GraphRow } from './api'
import { ago, counted, tr } from './language'
import { state } from './state'
import { folderName } from './wording'

/** One page of the history, as the Mac loads it at once. */
export const PAGE = 300
/** The Mac draws this many diff lines and says how many it left out. */
export const MOST_LINES = 400
/** Projects with more parallel branches than this are cut off at the right. */
export const MOST_LANES = 8

const noLanes: GraphRow = { lane: 0, incoming: [], passing: [], outgoing: [] }

export interface HistoryRow { commit: GitCommit; graph: GraphRow }

export const git = reactive({
  /** The project on screen. Everything else here belongs to it. */
  repo: null as string | null,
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
})

/** A slow answer must not land on a project the user has left. */
let copyAsk = 0
let historyAsk = 0
let detailsAsk = 0

export async function readCopy() {
  const repo = git.repo
  if (!repo) return
  const ask = ++copyAsk
  git.isLoadingCopy = true
  try {
    const copy = await gitWorkingCopy(repo)
    if (ask !== copyAsk || repo !== git.repo) return
    git.copy = copy
    git.isUnreadable = false
    if (!copy.files.some((file) => file.path === git.file)) git.file = copy.files[0]?.path ?? null
  } catch {
    if (ask !== copyAsk || repo !== git.repo) return
    git.copy = null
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
  git.copy = null
  git.file = null
  git.rows = []
  git.hasMore = false
  git.commit = null
  git.details = null
}

/** Both lists belong to one project, so the old ones go at once. */
export function openGit(repo: string) {
  if (repo !== git.repo) {
    git.repo = repo
    git.copy = null
    git.file = null
    git.rows = []
    git.hasMore = false
    git.limit = PAGE
    git.commit = null
    git.details = null
    git.isUnreadable = false
    git.historyFailed = false
    git.detailsFailed = false
  }
  void readCopy()
  void readHistory()
}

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
