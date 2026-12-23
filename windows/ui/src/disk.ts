import { computed, reactive } from 'vue'
import { diskContents, diskMap, type DiskContents, type DiskFolder, type DiskKind } from './api'
import { tr } from './language'

/** Windows does not care about case or slashes when it compares folders. */
const key = (path: string) => path.replace(/\\/g, '/').replace(/\/+$/, '').toLowerCase()

export const disk = reactive({
  /** Null until the user asks: measuring takes a while and nothing else needs it. */
  folders: null as DiskFolder[] | null,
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
  disk.isMeasuring = true
  disk.failed = false
  try {
    const found = await diskMap()
    if (mine !== maps) return
    disk.folders = found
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

export const kinds: Record<DiskKind, { title: () => string; tint: string; dot: string; advice: () => string }> = {
  tool: {
    title: () => tr('Clean in its tool', 'Atur dari alatnya'),
    tint: 'text-amber bg-amber/12',
    dot: 'bg-amber',
    advice: () => tr('Remove old versions, emulators or extensions from within the tool. Deleting the folder by hand can break it, so Prune does not offer that.',
      'Hapus versi, emulator, atau ekstensi lama dari dalam alatnya. Menghapus foldernya langsung bisa merusak alat itu, jadi Prune tidak menawarkannya.'),
  },
  data: {
    title: () => tr('View only', 'Hanya dilihat'),
    tint: 'text-blue bg-blue/12',
    dot: 'bg-blue',
    advice: () => tr('Your own files are in here, or files that Windows and your programs need. Prune only shows it, so you decide yourself what may go.',
      'Isinya file milikmu, atau file yang dibutuhkan Windows dan program kamu. Prune hanya menampilkannya, jadi kamu sendiri yang menentukan apa yang boleh dihapus.'),
  },
}

/** The kinds that have something on this PC, biggest first. */
export const legend = computed(() => (Object.keys(kinds) as DiskKind[])
  .map((kind) => ({
    kind,
    ...kinds[kind],
    bytes: (disk.folders ?? []).filter((folder) => folder.kind === kind).reduce((sum, folder) => sum + folderBytes(folder), 0),
  }))
  .filter((group) => group.bytes > 0)
  .sort((a, b) => b.bytes - a.bytes))

/** The last part of a path, for a row that shows the whole path below it. */
export const name = (path: string) => path.split(/[\\/]/).filter(Boolean).at(-1) ?? path

export const join = (folder: string, child: string) => `${folder.replace(/[\\/]+$/, '')}\\${child}`
