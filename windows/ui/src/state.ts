import { computed, reactive } from 'vue'
import { readUsage, scanWork, type Reading, type Work } from './api'

export type Section = 'overview' | 'work'

export const state = reactive({
  section: 'overview' as Section,
  /** False until the user said on the welcome screen that Prune may look. */
  hasStarted: localStorage.getItem('hasStarted') === 'yes',
  reading: null as Reading | null,
  work: null as Work | null,
  isScanning: false,
  scanFailed: false,
})

/** Worktrees made for a task, without each repo's own folder. */
export const openWork = computed(() => state.work?.items.filter((item) => !item.worktree.isMain) ?? [])

export async function rescan() {
  if (state.isScanning) return
  state.isScanning = true
  state.scanFailed = false
  try { state.work = await scanWork() } catch { state.scanFailed = true }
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
