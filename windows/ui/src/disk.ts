import { AppWindow, Folder, LayoutGrid, Settings, Wrench } from 'lucide-vue-next'
import { computed, reactive, type Component } from 'vue'
import { diskContents, diskMap, readDrives, type DiskContents, type DiskFolder, type Drive } from './api'
import type { Tint } from './colors'
import { tr } from './language'
import { isLinux, keyOf as key, slash } from './system'


export const disk = reactive({
  /** The one Windows is on comes first. */
  drives: [] as Drive[],
  /** The disk on screen, such as "D:\\"; empty for the one Windows is on. */
  drive: '',
  /** One map for each disk that was measured. */
  maps: {} as Record<string, DiskFolder[]>,
  /** Null until the user asks: measuring takes a while and nothing else needs it. */
  get folders(): DiskFolder[] | null { return this.maps[this.drive] ?? null },
  isMeasuring: false,
  failed: false,
  /** From the folder on the map down to the one on screen; empty means the overview. */
  trail: [] as string[],
  /** What is inside the last folder of the trail, when that is not a folder of the map. */
  contents: null as DiskContents | null,
  isLoadingContents: false,
  contentsFailed: false,
})

/** Answers arrive in any order; only the newest of its own kind may fill the screen. */
let maps = 0
let loads = 0

export const current = computed<DiskFolder | null>(
  () => (disk.folders ?? []).find((folder) => disk.trail[0] && key(folder.path) === key(disk.trail[0])) ?? null,
)
export const currentPath = computed(() => disk.trail.at(-1) ?? '')
export const currentParts = computed(() => (disk.trail.length === 1 ? current.value?.parts ?? null : disk.contents?.parts ?? null))
export const folderBytes = (folder: DiskFolder) => folder.parts.reduce((sum, part) => sum + part.bytes, 0)
export const total = (folders: DiskFolder[]) => folders.reduce((sum, folder) => sum + folderBytes(folder), 0)

/** What a folder is for. It gives the folder its colour, here and on Home. */
export type DiskGroup = 'files' | 'apps' | 'appData' | 'tools' | 'windows'
export const groups: Record<DiskGroup, { title: () => string; tint: Tint; icon: Component }> = {
  files: { title: () => tr('Your files', 'File kamu'), tint: 'blue', icon: Folder },
  apps: { title: () => tr('Apps', 'Aplikasi'), tint: 'violet', icon: AppWindow },
  appData: { title: () => tr('App data', 'Data app'), tint: 'amber', icon: Settings },
  tools: { title: () => tr('Developer tools', 'Alat developer'), tint: 'green', icon: Wrench },
  windows: { title: () => tr('Windows', 'Windows'), tint: 'dim', icon: LayoutGrid },
}
export function groupOf({ path, kind }: DiskFolder, drive = disk.drive): DiskGroup {
  if (kind === 'tool') return 'tools'
  const place = key(path)
  // Only the disk Windows is on has its folders.
  if (drive) return 'files'
  if (isLinux) return /\/\.(cache|config|local|var)$/.test(place) ? 'appData' : /^\/(opt|var)$/.test(place) ? 'apps' : place === '/usr' ? 'windows' : 'files'
  return place.includes('\\appdata') ? 'appData' : /\\program(data| files)/.test(place) ? 'apps' : /^[a-z]:\\windows/.test(place) ? 'windows' : 'files'
}

type DiskShares = Partial<Record<DiskGroup, number>>
/** How much each group takes. Kept from the last measurement, so Home does not start with one grey block. No names, only sizes. */
export const shares = computed<DiskShares | null>(() => {
  const folders = disk.maps['']
  if (!folders) return savedShares
  const found: DiskShares = {}
  for (const folder of folders) found[groupOf(folder, '')] = (found[groupOf(folder, '')] ?? 0) + folderBytes(folder)
  return found
})
const savedShares = readShares()
function readShares(): DiskShares | null {
  try { return JSON.parse(localStorage.getItem('diskShares') ?? 'null') } catch { return null }
}

async function load(path: string) {
  const mine = ++loads
  disk.contents = null
  disk.contentsFailed = false
  disk.isLoadingContents = true
  try {
    const found = await diskContents(path)
    if (mine === loads) disk.contents = found
  } catch {
    if (mine === loads) disk.contentsFailed = true
  } finally {
    if (mine === loads) disk.isLoadingContents = false
  }
}

export async function measure() {
  if (disk.isMeasuring) return
  const mine = ++maps
  const drive = disk.drive
  void loadDrives()
  disk.isMeasuring = true
  disk.failed = false
  try {
    const found = await diskMap(drive || null)
    if (mine !== maps) return
    disk.maps[drive] = found
    localStorage.setItem('diskShares', JSON.stringify(shares.value))
    // The page that was open may not be on the map any more.
    if (!disk.trail.length) return
    const first = found.find((folder) => key(folder.path) === key(disk.trail[0] ?? ''))
    if (!first) close()
    else if (disk.trail.length > 1) {
      const here = disk.trail.at(-1)
      if (here) void load(here)
    }
  } catch {
    if (mine === maps) disk.failed = true
  } finally {
    if (mine === maps) disk.isMeasuring = false
  }
}

export async function loadDrives() {
  const found = await readDrives().catch(() => null)
  if (!found) return
  disk.drives = found
  // It was unplugged.
  if (disk.drive && !found.some((drive) => drive.path === disk.drive)) { close(); disk.drive = '' }
}

export function pickDrive({ path, isSystem }: Drive) {
  const next = isSystem ? '' : path
  if (next === disk.drive) return
  close()
  disk.drive = next
  // An answer for the disk that was on screen is not wanted any more.
  maps++
  disk.isMeasuring = false
  disk.failed = false
  if (!disk.folders) void measure()
}

/** After something was deleted: the sizes on every map are old. */
export function measureAgain() {
  const wasMeasured = !!disk.folders
  disk.maps = Object.fromEntries(Object.entries(disk.maps).filter(([drive]) => drive === disk.drive || !drive))
  if (wasMeasured) void measure()
  else void loadDrives()
}

/** Opens one folder of the map itself. */
export function show(path: string) {
  disk.trail = [path]
  disk.contents = null
  loads++
}

/** Opens a folder from the list that is already on screen. */
export function open(path: string) {
  disk.trail = [...disk.trail, path]
  void load(path)
}

/** Back to the folder a level up, or to the map. */
export function up() {
  const trail = disk.trail.slice(0, -1)
  disk.trail = trail
  const here = trail.at(-1)
  if (trail.length > 1 && here) void load(here)
  else {
    disk.contents = null
    loads++
  }
}

export function close() {
  disk.trail = []
  disk.contents = null
  loads++
}

export const advice = (folder: DiskFolder) => folder.kind === 'tool'
  ? tr('Remove old versions, emulators or extensions from within the tool. Deleting the folder by hand can break it, so Prune does not offer that.',
      'Hapus versi, emulator, atau ekstensi lama dari dalam alatnya. Menghapus foldernya langsung bisa merusak alat itu, jadi Prune tidak menawarkannya.')
  : tr('Your own files are in here, or files that Windows and your programs need. Prune only shows it, so you decide yourself what may go.',
      'Isinya file milikmu, atau file yang dibutuhkan Windows dan program kamu. Prune hanya menampilkannya, jadi kamu sendiri yang menentukan apa yang boleh dihapus.')

/** The last part of a path, for a row that shows the whole path below it. */
export function name(path: string) {
  const parts = path.split(/[\\/]/).filter(Boolean)
  // "Local" and "Roaming" say nothing on their own.
  return parts.at(-2)?.toLowerCase() === 'appdata' ? parts.slice(-2).join('\\') : parts.at(-1) ?? path
}

export const join = (folder: string, child: string) => `${folder.replace(/[\\/]+$/, '')}${slash}${child}`
