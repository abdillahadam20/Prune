import { reactive, ref, watch } from 'vue'
import { appVersion, checkUpdate, downloadUpdate, startUpdate, type UpdateProblem } from './api'
import { git } from './git'
import { tr } from './language'
import { state } from './state'

/** Looking for a newer Prune: once a day by itself unless turned off, and on a click. Installing always takes a click. */
type Step = { kind: 'idle' | 'checking' | 'newest' } | { kind: 'found' | 'installing'; version: string } | { kind: 'failed'; problem: UpdateProblem }
export const updates = reactive({ step: { kind: 'idle' } as Step, version: '', isAsking: false })

export const checksDaily = ref(localStorage.getItem('checksForUpdates') !== 'no')
watch(checksDaily, (isOn) => localStorage.setItem('checksForUpdates', isOn ? 'yes' : 'no'))

const problems: UpdateProblem[] = ['offline', 'noAnswer', 'damaged', 'notPermitted']
const failed = (error: unknown): Step => ({ kind: 'failed', problem: problems.find((problem) => problem === error) ?? 'noAnswer' })
const isWaiting = () => updates.step.kind === 'idle' || updates.step.kind === 'newest'

/** Only makes the button appear. No question, and no word about a check that failed. */
export async function watchUpdates() {
  updates.version = await appVersion().catch(() => '')
  for (;;) {
    let hasFailed = false
    if (checksDaily.value && isWaiting()) {
      const version = await checkUpdate().catch(() => { hasFailed = true; return null })
      if (version && isWaiting()) updates.step = { kind: 'found', version }
    }
    // A PC that was offline for a moment should not wait a whole day.
    await new Promise((done) => setTimeout(done, (hasFailed ? 15 : 24 * 60) * 60 * 1000))
  }
}

export async function check() {
  if (updates.step.kind === 'checking' || updates.step.kind === 'installing') return
  // Already found: only the question is left.
  if (updates.step.kind === 'found') { updates.isAsking = true; return }
  updates.step = { kind: 'checking' }
  try {
    const version = await checkUpdate()
    updates.step = version ? { kind: 'found', version } : { kind: 'newest' }
    updates.isAsking = version !== null
  } catch (error) { updates.step = failed(error) }
}

/** Ends with Prune closing and opening again, but never while something is being deleted or git is busy. */
export async function install() {
  updates.isAsking = false
  if (updates.step.kind !== 'found') return
  updates.step = { kind: 'installing', version: updates.step.version }
  try {
    await downloadUpdate()
    while (state.isRunningPlan || git.running) await new Promise((done) => setTimeout(done, 300))
    await startUpdate()
  } catch (error) { updates.step = failed(error) }
}

export const problemText = (problem: UpdateProblem) => ({
  offline: tr('No connection. Check your internet, then try again.', 'Tidak ada koneksi. Cek internet kamu, lalu coba lagi.'),
  noAnswer: tr('GitHub did not say what the newest version is. Try again later.', 'GitHub tidak memberi tahu versi terbarunya. Coba lagi nanti.'),
  damaged: tr('The download did not match the release, so nothing was changed.', 'Unduhannya tidak cocok dengan rilisnya, jadi tidak ada yang diubah.'),
  notPermitted: tr('Windows did not let Prune replace itself. Download it by hand.', 'Windows tidak mengizinkan Prune mengganti dirinya. Unduh manual.'),
})[problem]
