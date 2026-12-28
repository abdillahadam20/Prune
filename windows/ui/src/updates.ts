import { reactive, ref, watch } from 'vue'
import { appVersion, checkUpdate, downloadUpdate, openReleasePage, startUpdate, type UpdateProblem } from './api'
import { git } from './git'
import { tr } from './language'
import { isLinux } from './system'
import { isGivingFeedback } from './feedback'
import { state } from './state'
import { tour } from './tour'

/** Looking for a newer Prune: once a day by itself unless turned off, and on a click. Installing always takes a click. */
type Step = { kind: 'idle' | 'checking' | 'newest' } | { kind: 'found' | 'installing'; version: string } | { kind: 'failed'; problem: UpdateProblem }
export const updates = reactive({ step: { kind: 'idle' } as Step, version: '', isAsking: false, showsNews: false })

export const checksDaily = ref(localStorage.getItem('checksForUpdates') !== 'no')
watch(checksDaily, (isOn) => localStorage.setItem('checksForUpdates', isOn ? 'yes' : 'no'))

const problems: UpdateProblem[] = ['offline', 'noAnswer', 'damaged', 'notPermitted']
const failed = (error: unknown): Step => ({ kind: 'failed', problem: problems.find((problem) => problem === error) ?? 'noAnswer' })
const isWaiting = () => !updates.isAsking && ['idle', 'newest', 'found'].includes(updates.step.kind)

/** Something new to tell, once after an update. Fixes only change the last number and stay silent. Versions up to 0.4.1 did not write theirs down. */
function greet(isNewUser: boolean) {
  const last = localStorage.getItem('lastVersion')
  if (updates.version) localStorage.setItem('lastVersion', updates.version)
  const minor = (version: string) => version.split('.').slice(0, 2).map(Number)
  const [major = 0, second = 0] = minor(updates.version), [oldMajor = 0, oldSecond = 0] = minor(last ?? '')
  updates.showsNews = updates.version !== '' && !isNewUser && (last === null || major > oldMajor || (major === oldMajor && second > oldSecond))
}

/** True once for a new version, and then once a week. */
function isDue(version: string) {
  const week = 7 * 24 * 60 * 60 * 1000
  if (localStorage.getItem('askedVersion') === version && Date.now() - Number(localStorage.getItem('askedAt')) < week) return false
  localStorage.setItem('askedVersion', version)
  localStorage.setItem('askedAt', String(Date.now()))
  return true
}

const isOccupied = () => state.isRunningPlan || git.running || state.isScanningSystem || tour.value !== null || isGivingFeedback.value || document.querySelector('dialog[open]') !== null

/** Makes the button appear, and asks when that is due. No word about a check that failed. */
export async function watchUpdates(isNewUser: boolean) {
  updates.version = await appVersion().catch(() => '')
  greet(isNewUser)
  for (;;) {
    let hasFailed = false
    if (checksDaily.value && isWaiting()) {
      const version = await checkUpdate().catch(() => { hasFailed = true; return null })
      if (version && isWaiting()) {
        updates.step = { kind: 'found', version }
        if (isDue(version)) {
          do await new Promise((done) => setTimeout(done, 1000)); while (isOccupied())
          if (isWaiting()) updates.isAsking = true
        }
      }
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
  // A package needs a password, so on Linux the user installs it. The button stays until the new one is there.
  if (isLinux) { void openReleasePage(); return }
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
