import { reactive } from 'vue'
import { forgetPullRequests, loadPullRequests, type OwnPullRequest, type PullProblem, type PullRequest, type Pulls } from './api'
import { tr } from './language'
import { state } from './state'

/** Off until the user turns it on, because it asks GitHub again after every scan. */
export const pulls = reactive({
  isOn: localStorage.getItem('showsPullRequests') === 'yes',
  /** Any choice counts, so the offer never comes back after the user made one. */
  wasOffered: localStorage.getItem('declinedPullRequests') === 'yes',
  isLoading: false,
  problem: null as PullProblem | null,
  failed: false,
  /** The user's own, in every project. Null until the first answer. */
  own: null as OwnPullRequest[] | null,
})

export function declinePulls() {
  localStorage.setItem('declinedPullRequests', 'yes')
  pulls.wasOffered = true
}

export async function setPulls(isOn: boolean) {
  declinePulls()
  pulls.isOn = isOn
  localStorage.setItem('showsPullRequests', isOn ? 'yes' : 'no')
  pulls.problem = null
  pulls.failed = false
  if (isOn) return loadPulls()
  pulls.own = null
  await forget()
}

/** Does nothing while it is switched off. */
export async function loadPulls() {
  if (!pulls.isOn || pulls.isLoading) return
  pulls.isLoading = true
  try {
    const answer = await loadPullRequests()
    // Switched off in the meantime: the core just took the answer in, so it has to drop it again.
    if (!pulls.isOn) return await forget()
    attach(answer)
    pulls.failed = false
    pulls.problem = answer.problem
    // Without an answer the last list stands.
    if (answer.own) pulls.own = answer.own
  } catch { pulls.failed = pulls.isOn } finally { pulls.isLoading = false }
}

const forget = async () => { await forgetPullRequests().then(attach).catch(() => {}) }

function attach({ tasks }: Pulls) {
  const found = new Map(tasks.map((task) => [task.path, task]))
  for (const item of state.work?.items ?? []) {
    const task = found.get(item.worktree.path)
    if (task) Object.assign(item, { pullRequest: task.pullRequest, category: task.category })
  }
}

/** The one thing about it that matters most now. `head` is the last commit in the task's folder. */
export function pullSummary(pull: PullRequest, head: string) {
  const what = () => {
    switch (pull.state) {
      case 'merged': return pull.head !== head ? tr('merged, newer commits here', 'digabung, ada commit baru di sini')
        : pull.isInMain ? tr('merged', 'sudah digabung') : tr('merged into ', 'digabung ke ') + pull.base
      case 'closed': return tr('closed without merging', 'ditutup tanpa digabung')
      case 'draft': return tr('is a draft', 'masih draf')
      case 'open': return pull.hasFailedChecks ? tr('has failed checks', 'gagal di pemeriksaan otomatis')
        : pull.changesRequested ? tr('needs changes', 'minta diperbaiki')
          : pull.isApproved ? tr('approved', 'sudah disetujui') : tr('waits for review', 'menunggu review')
    }
  }
  return `PR #${pull.number} ${what()}`
}

export function ownReason({ trouble, stage }: OwnPullRequest) {
  // A trouble says more than the stage alone.
  switch (trouble) {
    case 'conflict': return tr('Conflicts with the main version', 'Bentrok dengan versi utama')
    case 'failedChecks': return tr('Checks failed', 'Gagal di pemeriksaan otomatis')
    case 'changesRequested': return tr('Changes requested', 'Minta diperbaiki')
    case 'checksRunning': return tr('Approved, checks still running', 'Disetujui, pemeriksaan masih berjalan')
  }
  switch (stage) {
    case 'needsYou': return tr('Needs a look', 'Perlu dicek dulu')
    case 'ready': return tr('Approved, ready to merge', 'Disetujui, siap digabung')
    case 'waiting': return tr('Waiting for review', 'Menunggu review')
    case 'draft': return tr('Draft', 'Draf')
    case 'merged': return tr('Merged', 'Sudah digabung')
  }
}
