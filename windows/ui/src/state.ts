import { computed, reactive } from 'vue'
import { readUsage, runPlan, scanClean, scanWork, type Cleanable, type Outcome, type Reading, type Work, type WorkItem } from './api'
import { tr } from './language'
import { displayName } from './wording'

export type Section = 'overview' | 'work' | 'git' | 'clean' | 'disk'

/** One thing the plan can delete. */
export interface PlanItem { id: string; name: string; bytes: number; path: string; work: WorkItem | null }
export interface PlanResult { item: PlanItem; outcome: Outcome }

export const state = reactive({
  section: 'overview' as Section,
  /** False until the user said on the welcome screen that Prune may look. */
  hasStarted: localStorage.getItem('hasStarted') === 'yes',
  reading: null as Reading | null,
  work: null as Work | null,
  isScanning: false,
  scanFailed: false,
  cleanable: null as Cleanable | null,
  /** What the user wants to keep. Everything else on the Clean screen is in the plan. */
  kept: new Set<string>(),
  isRunningPlan: false,
  planFailed: false,
  results: null as PlanResult[] | null,
})

/** Worktrees made for a task, without each repo's own folder. */
export const openWork = computed(() => state.work?.items.filter((item) => !item.worktree.isMain) ?? [])

export const cleanItems = computed<PlanItem[]>(() => {
  if (!state.cleanable) return []
  const worktrees = state.cleanable.worktrees.flatMap(({ path, bytes }): PlanItem[] => {
    const work = openWork.value.find((item) => item.worktree.path === path)
    return work ? [{ id: path, name: displayName(work), bytes, path, work }] : []
  })
  const caches = state.cleanable.caches.map((cache): PlanItem => ({ ...cache, name: cache.id === 'temp' ? tr('Old temporary files', 'File sementara lama') : cache.name, work: null }))
  return [...worktrees, ...caches].sort((a, b) => b.bytes - a.bytes)
})
export const planItems = computed(() => cleanItems.value.filter((item) => !state.kept.has(item.id)))
export const total = (items: PlanItem[]) => items.reduce((sum, item) => sum + item.bytes, 0)

export function toggle(item: PlanItem) {
  if (!state.kept.delete(item.id)) state.kept.add(item.id)
}

/** Deletes exactly the given items: the ones the question named. */
export async function runConfirmed(items: PlanItem[]) {
  if (state.isRunningPlan || state.isScanning) return
  state.isRunningPlan = true
  state.planFailed = false
  try {
    const ran = await runPlan(items.filter((item) => item.work).map((item) => item.id), items.filter((item) => !item.work).map((item) => item.id))
    state.results = ran.flatMap(({ id, outcome }) => {
      const item = items.find((item) => item.id === id)
      return item ? [{ item, outcome }] : []
    })
    // Off the lists at once; the next scan takes a while.
    const gone = new Set(ran.filter(({ outcome }) => outcome.kind === 'done').map(({ id }) => id))
    if (state.cleanable) {
      state.cleanable.worktrees = state.cleanable.worktrees.filter((item) => !gone.has(item.path))
      state.cleanable.caches = state.cleanable.caches.filter((item) => !gone.has(item.id))
    }
    if (state.work) state.work.items = state.work.items.filter((item) => !gone.has(item.worktree.path))
  } catch { state.planFailed = true }
  state.isRunningPlan = false
}

export async function rescan() {
  if (state.isScanning || state.isRunningPlan) return
  state.isScanning = true
  state.scanFailed = false
  try {
    state.work = await scanWork()
    state.cleanable = await scanClean()
  } catch { state.scanFailed = true }
  state.isScanning = false
}

export function start() {
  localStorage.setItem('hasStarted', 'yes')
  state.hasStarted = true
  void rescan()
}

export async function watchUsage() {
  state.reading = await readUsage().catch(() => null)
  setTimeout(watchUsage, 2000)
}
