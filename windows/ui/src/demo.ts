import type { Category, Cleanable, Ran, Reading, State, Work, WorkItem } from './api'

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

const local = 'C:\\Users\\dina\\AppData\\Local'
const clean: Cleanable = {
  worktrees: work.items.filter((item) => item.category === 'done').map((item, index) => ({ path: item.worktree.path, bytes: [1.4, 0.9, 0.6][index]! * GB })),
  caches: [
    { id: 'gradle', name: 'Gradle', path: 'C:\\Users\\dina\\.gradle\\caches', bytes: 3.1 * GB },
    { id: 'npm', name: 'npm', path: `${local}\\npm-cache\\_cacache`, bytes: 1.8 * GB },
    { id: 'chrome', name: 'Google Chrome', path: `${local}\\Google\\Chrome\\User Data`, bytes: 0.7 * GB },
    { id: 'temp', name: 'Temp', path: `${local}\\Temp`, bytes: 0.4 * GB },
  ],
}

/** Deletes nothing: it only answers what the core would say. */
const run = ({ worktrees, caches }: { worktrees: string[]; caches: string[] }): Ran[] => [
  ...clean.worktrees.filter((item) => worktrees.includes(item.path)).map((item, index): Ran => index === 1
    ? { id: item.path, outcome: { kind: 'skipped', reason: 'filesOpen' } }
    : { id: item.path, outcome: { kind: 'done', freed: item.bytes, note: null } }),
  ...clean.caches.filter((item) => caches.includes(item.id)).map((item): Ran => ({ id: item.id, outcome: { kind: 'done', freed: item.bytes, note: null } })),
]

export const answers: Record<string, unknown> = { read_usage: usage, scan_work: work, scan_clean: clean, run_plan: run }
