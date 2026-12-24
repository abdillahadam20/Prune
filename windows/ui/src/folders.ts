import { reactive } from 'vue'
import type { FolderWork } from './api'
import { ago, tr } from './language'
import { folderName } from './wording'

/** How far a folder without git is. Only dates and the user's own mark can tell. */
export type Progress = 'active' | 'untouched' | 'finished'

/** When the user called a folder finished, in seconds. A change after that puts it back in progress. */
const finished = reactive<Record<string, number>>(saved())
function saved() {
  try { return JSON.parse(localStorage.getItem('finishedFolders') ?? '{}') ?? {} } catch { return {} }
}

export function progress(folder: FolderWork): Progress {
  const marked = finished[folder.path]
  return marked && folder.latest.changedAt <= marked ? 'finished' : folder.files.length ? 'active' : 'untouched'
}

export function setFinished(folder: FolderWork, isFinished: boolean) {
  if (isFinished) finished[folder.path] = Date.now() / 1000
  else delete finished[folder.path]
  localStorage.setItem('finishedFolders', JSON.stringify(finished))
}

export const progresses: Record<Progress, { title: () => string; tint: string }> = {
  active: { title: () => tr('In progress', 'Sedang dikerjakan'), tint: 'text-blue bg-blue/12' },
  untouched: { title: () => tr('Untouched for a month', 'Lama tidak disentuh'), tint: 'text-amber bg-amber/12' },
  finished: { title: () => tr('Finished', 'Selesai'), tint: 'text-green bg-green/12' },
}

export const nameOf = (folder: FolderWork) => folder.isLoose
  ? tr(`Loose files in ${folderName(folder.path)}`, `File lepas di ${folderName(folder.path)}`) : folderName(folder.path)

export function subtitleOf(folder: FolderWork) {
  const changed = ago(folder.latest.changedAt)
  if (folder.isLoose) return tr('Changed ', 'Diubah ') + changed
  return folderName(folder.path.replace(/[\\/][^\\/]+[\\/]?$/, '')) + tr(', changed ', ', diubah ') + changed
}
