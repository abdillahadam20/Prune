import { disk, total as mapTotal } from '../../disk'
import { counted, gigabytes, tr } from '../../language'
import { activeFolders, cleanItems, openWork, state, total, type ScanStep } from '../../state'

export const scanWords: Record<ScanStep, { name: () => string; title: () => string; result: () => string }> = {
  projects: { name: () => tr('Projects', 'Proyek'), title: () => tr('Looking for projects…', 'Mencari proyek…'), result: () => counted(openWork.value.length + activeFolders.value.length, 'task', 'pekerjaan') },
  sizes: { name: () => tr('Sizes', 'Ukuran'), title: () => tr('Measuring sizes…', 'Menghitung ukuran…'), result: () => state.cleanable ? tr(`${gigabytes(total(cleanItems.value))} can go`, `${gigabytes(total(cleanItems.value))} bisa dihapus`) : '' },
  apps: { name: () => tr('Apps', 'App'), title: () => tr('Checking apps…', 'Memeriksa app…'), result: () => state.installed ? counted(state.installed.length, 'app', 'app') : '' },
  folders: { name: () => tr('Folders', 'Folder'), title: () => tr('Measuring folders…', 'Mengukur folder…'), result: () => disk.folders ? gigabytes(mapTotal(disk.folders)) : '' },
}

const key = (step: ScanStep) => `scanSeconds.${step}`
/** How long each step took last time on this PC. */
export const remember = (step: ScanStep, seconds: number) => localStorage.setItem(key(step), String(seconds))

/** How far a step probably is. Slows down on the way and never says it is done; only the step itself does. */
export const share = (step: ScanStep, seconds: number) => 0.94 * (1 - Math.exp(-1.8 * Math.max(seconds, 0) / Math.max(Number(localStorage.getItem(key(step))) || 8, 1)))
