import type { Category, Reading, State, Work, WorkItem } from './api'

const GB = 1_000_000_000
const GiB = 1_073_741_824

function task(repo: string, branch: string, hours: number, category: Category, state: State, more: Partial<WorkItem> = {}): WorkItem {
  return {
    repo: `C:\\Users\\dina\\Code\\${repo}`,
    worktree: { path: `C:\\Users\\dina\\Code\\${repo}-${branch.split('/').pop()}`, head: 'a1b2c3d', branch, isMain: false, isLocked: false },
    state, category, uncommittedFiles: 0, lastCommit: Date.now() / 1000 - hours * 3600, localOnlyFiles: [], runningProgram: null, ...more,
  }
}

const usage: Reading = {
  usage: { memoryUsed: 11.2 * GiB, memoryTotal: 16 * GiB, swapUsed: 2.4 * GiB, swapTotal: 8 * GiB, diskFree: 61 * GB, diskTotal: 512 * GB },
  health: { value: 85, level: 'healthy', problems: ['disk'] },
}

const work: Work = {
  repos: ['C:\\Users\\dina\\Code\\web-shop', 'C:\\Users\\dina\\Code\\travel-blog'],
  items: [
    task('web-shop', 'feat/one-page-checkout', 2, 'active', { kind: 'unmerged', ahead: 3 }, { uncommittedFiles: 2 }),
    task('travel-blog', 'feat/dark-mode', 26, 'active', { kind: 'unmerged', ahead: 1 }),
    task('web-shop', 'feat/search-filters', 74, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'fix/invoice-total', 146, 'done', { kind: 'merged', into: 'main' }),
    task('travel-blog', 'feat/photo-gallery', 190, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'feat/coupon-codes', 125, 'needsCheck', { kind: 'merged', into: 'main' }, { localOnlyFiles: ['.env'] }),
  ],
}

export const answers: Record<string, unknown> = { read_usage: usage, scan_work: work }
