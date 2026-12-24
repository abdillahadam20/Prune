import { gitHistory, type BranchLine, type GitCommit, type GraphRow } from './api'
import type { Tint } from './colors'
import { git } from './git'
import { state } from './state'

/** Projects with more parallel branches than this are cut off at the right. */
export const MOST_LANES = 8
export const STEP = 14
const lanes: Tint[] = ['blue', 'green', 'violet', 'amber', 'red']
export const laneTint = (lane: number) => lanes[lane % lanes.length]!

export interface HistoryRow { commit: GitCommit; graph: GraphRow; isUnpushed: boolean }
/** A commit, or a new day with the branch lines that run past its heading. */
export type Entry = { day: number; through: number[] } | { row: HistoryRow }
export interface History { rows: HistoryRow[]; entries: Entry[]; start: HistoryRow | null; hasMore: boolean }

/** Lanes these rows need. */
export const width = (rows: HistoryRow[], most = MOST_LANES) =>
  Math.min(rows.reduce((widest, { graph }) => Math.max(widest, graph.lane + 1, ...[...graph.incoming, ...graph.passing, ...graph.outgoing].map((lane) => lane + 1)), 1), most)

/** One branch, or everything without one. */
export async function loadHistory(repo: string, line: BranchLine | null, limit: number): Promise<History> {
  const read = await gitHistory(repo, line && { tip: line.tip, isOwn: line.ahead > 0 && !line.isMain }, limit)
  const unpushed = new Set(read.unpushed)
  const rows = read.commits.map((commit, index) => ({ commit, graph: read.rows[index]!, isUnpushed: unpushed.has(commit.hash) }))
  return { rows, entries: line ? rows.map((row) => ({ row })) : byDay(rows), start: read.start && { ...read.start, isUnpushed: false }, hasMore: read.hasMore }
}

function byDay(rows: HistoryRow[]) {
  const entries: Entry[] = []
  let day = Infinity
  rows.forEach((row, index) => {
    const own = new Date(row.commit.date * 1000).setHours(0, 0, 0, 0)
    // Branches can put an older commit first. A day never gets a second heading.
    if (own < day) {
      const above = rows[index - 1]?.graph
      entries.push({ day: own, through: above ? [...new Set([...above.passing, ...above.outgoing])] : [] })
      day = own
    }
    entries.push({ row })
  })
  return entries
}

export type LineGroup = 'working' | 'main' | 'joined'

/** Where a branch belongs. */
export function groupOf(line: BranchLine): LineGroup {
  if (line.isMain) return 'main'
  // The branch you are on is what you work on, also before its first commit.
  return line.name === git.copy?.branch || (line.ahead > 0 && !wasMerged(line)) ? 'working' : 'joined'
}

/** A squash merge leaves the branch's own commits outside main, which the scan of the work folders sees through. */
const wasMerged = (line: BranchLine) => (state.work?.items ?? []).some((item) => item.repo === git.repo && item.worktree.branch === line.name && item.state.kind === 'merged')

/** The colour a branch has everywhere in the history. */
export function tintOf(line: BranchLine): Tint {
  const group = groupOf(line)
  return group === 'main' ? 'green' : group === 'joined' ? 'violet' : line.name === git.copy?.branch ? 'blue' : 'amber'
}
