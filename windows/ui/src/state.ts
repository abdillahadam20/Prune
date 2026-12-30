import { computed, reactive } from 'vue'
import { checkTasks, chooseFolders, openApps, readDevice, readDiskStates, readDocker, readUsage, runPlan, scanClean, scanInstalled, scanStartup, scanWork, type Category, type Cleanable, type Device, type DiskState, type DockerThing, type FolderEntry, type FolderWork, type InstalledApp, type OpenApp, type Outcome, type Reading, type StartupItem, type Usage, type Work, type WorkItem } from './api'
import { browser, closeFolders, isTicked, openFolder, parentOf, readAgain, setTicked, takeOff } from './browser'
import { close, disk, measure, measureAgain } from './disk'
import { nameOf, progress } from './folders'
import { sameFolder, tr } from './language'
import { loadPulls } from './pulls'
import { branchToReturnTo, displayName, folderName, removalBlocker, thingName } from './wording'
import { isLinux, keyOf, slash } from './system'

export type Section = 'overview' | 'clean' | 'optimize' | 'uninstall' | 'disk' | 'work' | 'git'
/** What a scan is busy with, in order. */
export const scanSteps = ['projects', 'sizes', 'apps', 'folders'] as const
export type ScanStep = typeof scanSteps[number]

/** One thing the plan can delete, close or uninstall. `thing` is a container, volume or image picked by hand. For an app, `bytes` is memory. `isOpenTask` marks work the user picked: a task that is not finished, a `folder` without git, or a `file` ticked in a folder. */
export interface PlanItem { id: string; name: string; bytes: number; path: string; work: WorkItem | null; isOpenTask?: boolean; folder?: FolderWork; file?: FolderEntry; isTool?: boolean; startsTicked?: boolean; app?: OpenApp; uninstall?: InstalledApp; thing?: DockerThing }
/** What the Clean screen shows. */
export type CleanPart = 'all' | 'finished' | 'developer' | 'apps'
/** What the Work screen shows. */
export type WorkFilter = 'all' | 'folders' | 'pulls' | Category
export interface PlanResult { item: PlanItem; outcome: Outcome; isInBin: boolean }

function savedRoots(): string[] {
  try {
    const saved: unknown = JSON.parse(localStorage.getItem('workFolders') ?? '[]')
    return Array.isArray(saved) ? saved.filter((path) => typeof path === 'string') : []
  } catch { return [] }
}

export const state = reactive({
  section: 'overview' as Section,
  /** False until the user said on the welcome screen that Prune may look. */
  hasStarted: localStorage.getItem('hasStarted') === 'yes',
  reading: null as Reading | null,
  work: null as Work | null,
  /** Path of the task whose page is open on the Work screen. */
  openedWork: null as string | null,
  workFilter: 'all' as WorkFilter,
  /** The folder picked on the Work screen, such as C:\Users\dina\Code. Null shows all of them. */
  workFolder: null as string | null,
  /** When the state of the tasks was last read. */
  checkedAt: null as number | null,
  /** The row whose contents are open on the Clean screen. */
  openedClean: null as string | null,
  /** The page with everything Docker holds. */
  opensDocker: false,
  isReadingDocker: false,
  dockerFailed: false,
  cleanPart: 'all' as CleanPart,
  isScanning: false,
  scanFailed: false,
  /** False when work is looked for only in the chosen folders. */
  searchesHome: localStorage.getItem('searchesHome') !== 'no',
  /** Folders to check on the Work screen. Empty means Desktop, Documents and Downloads. */
  chosenRoots: savedRoots(),
  /** Null when no scan runs. */
  scanStep: null as ScanStep | null,
  /** The whole PC is being scanned, and Home shows it. */
  isScanningSystem: false,
  scannedAt: null as number | null,
  cleanable: null as Cleanable | null,
  /** What the user wants to keep. Everything else on the Clean screen is in the plan. */
  kept: new Set<string>(),
  /** Tasks the user picked although nothing says they may go. Nothing is ticked for them. */
  picked: new Set<string>(),
  /** Memory over the last five minutes, from when Prune was opened. */
  memoryHistory: [] as { at: number; used: number }[],
  /** How busy the processor was over the same time, from 0 to 1. */
  cpuHistory: [] as { at: number; share: number }[],
  /** Biggest first; null until the first reading. */
  apps: null as OpenApp[] | null,
  appsFailed: false,
  /** Runs of apps the user wants to close. Nothing is ticked for them. */
  ticked: new Set<string>(),
  /** Null until the first scan reached them. */
  installed: null as InstalledApp[] | null,
  isScanningInstalled: false,
  installedFailed: false,
  /** Apps the user wants to uninstall. Nothing is ticked for them. */
  uninstall: new Set<string>(),
  /** Leftover folders the user took the tick off in the question. */
  keptLeftovers: new Set<string>(),
  /** What opens together with Windows; null until someone looks. */
  startup: null as StartupItem[] | null,
  startupFailed: false,
  device: null as Device | null,
  diskStates: [] as DiskState[],
  isRunningPlan: false,
  planFailed: false,
  results: null as PlanResult[] | null,
  /** What the PC itself said before and after the plan ran. */
  measured: null as { before: Usage; after: Usage } | null,
})

/** Worktrees made for a task, without each repo's own folder. */
export const openWork = computed(() => state.work?.items.filter((item) => !item.worktree.isMain) ?? [])

const parentFolder = (path: string) => path.replace(/[\\/][^\\/]+[\\/]?$/, '')
const isShown = (item: WorkItem) => !state.workFolder || sameFolder(parentFolder(item.repo), state.workFolder)
/** Tasks in the picked folder. */
export const shownWork = computed(() => openWork.value.filter(isShown))
/** Projects in the picked folder that are still on a branch that is merged. */
export const projectsOnMergedBranch = computed(() => (state.work?.items ?? []).filter((item) => isShown(item) && branchToReturnTo(item) !== null))
/** Servers in the picked folder, each with the task or project it works in. */
export const shownServers = computed(() => (state.work?.items ?? []).filter(isShown).flatMap((item) => item.servers.map((server) => ({ server, item }))).sort((a, b) => a.server.ports[0]! - b.server.ports[0]!))
/** Folders that hold projects with open tasks or running servers, the one with the most tasks first. */
export const workFolders = computed(() => {
  const found = new Map<string, { path: string; items: WorkItem[]; servers: number }>()
  for (const item of state.work?.items ?? []) {
    const path = parentFolder(item.repo)
    const folder = found.get(keyOf(path)) ?? { path, items: [], servers: 0 }
    found.set(keyOf(path), folder)
    folder.servers += item.servers.length
    if (!item.worktree.isMain) folder.items.push(item)
  }
  return [...found.values()].filter(({ items, servers }) => items.length || servers).sort((a, b) => b.items.length - a.items.length || a.path.localeCompare(b.path))
})

/** Plain folders on the Work screen, wherever they come from. One folder can sit in two chosen ones. */
export const allFolders = computed(() => {
  if (!state.chosenRoots.length) return state.work?.folders ?? []
  const found = state.chosenRoots.flatMap((root) => chosenIn(root)?.folders ?? [])
  return found.filter((folder, index) => found.findIndex(({ path }) => path === folder.path) === index)
})
export const activeFolders = computed(() => allFolders.value.filter((folder) => progress(folder) === 'active'))
/** What was found in a chosen folder. Undefined until it is read. */
export const chosenIn = (root: string) => state.work?.chosen.find((found) => found.path === root)
/** The projects in a chosen folder themselves; their worktrees are tasks. */
export const projectsIn = (root: string) => (state.work?.items ?? []).filter((item) => item.worktree.isMain && chosenIn(root)?.repos.includes(item.repo))

const cacheNames: Record<string, () => string> = {
  temp: () => tr('Old temporary files', 'File sementara lama'),
  'docker:buildCache': () => tr('Docker build cache', 'Cache build Docker'),
  'docker:images': () => tr('Old Docker images', 'Image Docker lama'),
}
export const isDocker = (item: PlanItem) => item.id.startsWith('docker:')
export const cleanItems = computed<PlanItem[]>(() => {
  if (!state.cleanable) return []
  const worktrees = state.cleanable.worktrees.flatMap(({ path, bytes }): PlanItem[] => {
    const work = openWork.value.find((item) => item.worktree.path === path)
    return work?.category === 'done' ? [{ id: path, name: displayName(work), bytes, path, work }] : []
  })
  const caches = state.cleanable.caches.map((cache): PlanItem => ({ ...cache, name: cacheNames[cache.id]?.() ?? cache.name, work: null }))
  return [...worktrees, ...caches].sort((a, b) => b.bytes - a.bytes)
})
/** Containers, volumes and images the user may pick. Nothing is ticked for them. */
export const thingItem = (thing: DockerThing): PlanItem => ({ id: `thing:${thing.kind}:${thing.id}`, name: thingName(thing), bytes: thing.bytes ?? 0, path: '', work: null, startsTicked: false, thing })
export const thingItems = computed(() => {
  const docker = state.cleanable?.docker
  return docker ? [docker.containers, docker.volumes, docker.images].flat().flatMap(({ thing }) => thing ? [thingItem(thing)] : []) : []
})
/** Tasks that are not finished. What a program uses or git locked cannot be picked. */
export const openTaskItems = computed<PlanItem[]>(() => (state.cleanable?.worktrees ?? []).flatMap(({ path, bytes }): PlanItem[] => {
  const work = openWork.value.find((item) => item.worktree.path === path)
  return work && work.category !== 'done' && !removalBlocker(work) ? [{ id: `task:${path}`, name: displayName(work), bytes, path, work, isOpenTask: true }] : []
}))
/** Folders without git. Only the user knows whether one is finished, so none starts ticked. */
export const folderItems = computed(() => allFolders.value.map((folder): PlanItem => ({ id: `folder:${folder.path}`, name: nameOf(folder), bytes: folder.bytes, path: folder.path, work: null, isOpenTask: true, folder })))
/** Files and folders ticked while looking through a folder, except those that already go along with something else. */
export const fileItems = computed((): PlanItem[] => {
  const ticked = [...browser.ticked.values()]
  if (!ticked.length) return []
  const picked = folderItems.value.filter(isPlanned).map((item) => item.folder!)
  const whole = [...picked.filter((folder) => !folder.isLoose).map((folder) => folder.path), ...ticked.filter((entry) => entry.kind === 'folder').map((entry) => entry.path)].map(keyOf)
  const own = new Set(picked.filter((folder) => !folder.isLoose).map((folder) => keyOf(folder.path)))
  const loose = new Set(picked.filter((folder) => folder.isLoose).map((folder) => keyOf(folder.path)))
  return ticked.filter((entry) => {
    const key = keyOf(entry.path)
    return !own.has(key) && !whole.some((folder) => key.startsWith(folder + slash)) && !(entry.kind !== 'folder' && loose.has(keyOf(parentOf(entry.path))))
  }).sort((a, b) => b.bytes - a.bytes).map((file) => ({ id: `file:${file.path}`, name: folderName(file.path), bytes: file.bytes, path: file.path, work: null, isOpenTask: true, file }))
})
/** What the plan would do with a task. Null when it cannot go, or before its size is known. */
export const planItemOf = (work: WorkItem) => [...cleanItems.value, ...openTaskItems.value].find((item) => item.work?.worktree.path === work.worktree.path) ?? null
/** A folder that is gone may be in the Recycle Bin, and needs git's record when it is put back. */
const startsTicked = (item: PlanItem) => !item.isOpenTask && item.startsTicked !== false && item.work?.state.kind !== 'missing'
export const isPlanned = (item: PlanItem): boolean => item.file ? isTicked(item.file) : startsTicked(item) ? !state.kept.has(item.id) : state.picked.has(item.id)
export const appItems = computed(() => (state.apps ?? []).filter((app) => !app.program && state.ticked.has(runOf(app)))
  .map((app): PlanItem => ({ id: `app:${app.pid}`, name: app.name, bytes: app.memory, path: '', work: null, app })))
export const uninstallItems = computed(() => (state.installed ?? []).filter((app) => !app.blocker && state.uninstall.has(app.id)).map(uninstallItem))
export const uninstallItem = (app: InstalledApp): PlanItem => ({ id: `uninstall:${app.id}`, name: app.name, bytes: app.appBytes, path: '', work: null, uninstall: app })
export const isDisk = (item: PlanItem) => !item.app && !item.uninstall
export const planItems = computed(() => [...[...cleanItems.value, ...thingItems.value, ...openTaskItems.value, ...folderItems.value].filter(isPlanned), ...fileItems.value, ...appItems.value, ...uninstallItems.value])
export const total = (items: PlanItem[]) => items.reduce((sum, item) => sum + item.bytes, 0)

/** Windows gives pids out again, so the start belongs to it. */
export const runOf = (app: OpenApp) => `${app.pid} ${app.startedAt}`
const IDLE_AFTER = 30 * 60
/** Linux does not tell which app is in front, so there nobody can say how long one was left alone. */
export const isIdle = (app: OpenApp) => !isLinux && !app.program && app.idleSeconds >= IDLE_AFTER

/** An old result would hide the button for what is ticked now. One that is still being made stays. */
export function dismissResults() { if (!state.isRunningPlan) state.results = null }

export function toggleApp(app: OpenApp) {
  dismissResults()
  if (!state.ticked.delete(runOf(app))) state.ticked.add(runOf(app))
}

export function toggleUninstall(app: InstalledApp) {
  dismissResults()
  if (!state.uninstall.delete(app.id)) state.uninstall.add(app.id)
}

export async function refreshInstalled() {
  if (state.isScanningInstalled || state.isRunningPlan) return
  state.isScanningInstalled = true
  state.installedFailed = false
  try { state.installed = await scanInstalled() } catch { state.installedFailed = true }
  state.isScanningInstalled = false
}

export async function refreshStartup() {
  const items = await scanStartup().catch(() => null)
  state.startupFailed = !items
  if (items) state.startup = items
}

export async function loadDevice() {
  state.device = await readDevice().catch(() => null)
  state.diskStates = await readDiskStates().catch(() => [])
}

export function tick(entries: FolderEntry[], isOn: boolean) {
  dismissResults()
  setTicked(entries, isOn)
}

export function toggle(item: PlanItem) {
  dismissResults()
  if (item.file) { setTicked([item.file], !isTicked(item.file)); return }
  const changed = startsTicked(item) ? state.kept : state.picked
  if (!changed.delete(item.id)) changed.add(item.id)
}

/** Windows needs a moment to take the memory of a closed app back. */
async function readAfter(before: Usage, closedApps: boolean) {
  if (closedApps) await new Promise((done) => setTimeout(done, 1500))
  const after = await readUsage().catch(() => null)
  return after && { before, after: after.usage }
}

/** Deletes and closes exactly the given items: the ones the question named. */
export async function runConfirmed(items: PlanItem[], isPermanent: boolean) {
  if (state.isRunningPlan || state.isScanning) return
  state.isRunningPlan = true
  state.planFailed = false
  state.results = null
  state.measured = null
  const before = state.reading?.usage ?? null
  try {
    const paths = (belongs: (item: PlanItem) => boolean) => items.filter(belongs).map((item) => item.path)
    const ran = await runPlan(paths((item) => !!item.work && !item.isOpenTask), paths((item) => !!item.work && !!item.isOpenTask), paths((item) => !!item.folder),
      items.flatMap(({ file }) => file ? [{ path: file.path, bytes: file.bytes, touchedAt: file.touchedAt }] : []), isPermanent, items.filter((item) => !item.work && !item.folder && !item.file && !item.thing && isDisk(item)).map((item) => item.id),
      items.flatMap(({ app }) => app ? [{ pid: app.pid, startedAt: app.startedAt }] : []), items.flatMap(({ uninstall }) => uninstall ? [{ id: uninstall.id, leftovers: uninstall.leftovers.filter((path) => !state.keptLeftovers.has(path)) }] : []), items.flatMap(({ thing }) => thing ? [{ kind: thing.kind, id: thing.id }] : []))
    state.results = ran.flatMap(({ id, outcome }) => {
      const item = items.find((item) => item.id === id)
      return item ? [{ item, outcome, isInBin: !!item.isOpenTask && !isPermanent }] : []
    })
    // Off the lists at once; the next scan takes a while.
    const gone = new Set(ran.filter(({ outcome }) => outcome.kind === 'done').map(({ id }) => id))
    if (state.cleanable) {
      state.cleanable.worktrees = state.cleanable.worktrees.filter((item) => !gone.has(item.path) && !gone.has(`task:${item.path}`))
      state.cleanable.caches = state.cleanable.caches.filter((item) => !gone.has(item.id))
      const { docker } = state.cleanable
      if (docker) {
        for (const kind of ['containers', 'volumes', 'images'] as const) docker[kind] = docker[kind].filter(({ thing }) => !thing || !gone.has(thingItem(thing).id))
        if (gone.has('docker:buildCache')) docker.builds = docker.builds.filter(({ canGo }) => !canGo)
        if (gone.has('docker:images')) docker.images = docker.images.filter(({ canGo }) => !canGo)
      }
    }
    if (state.work) {
      state.work.items = state.work.items.filter((item) => !gone.has(item.worktree.path) && !gone.has(`task:${item.worktree.path}`))
      const isLeft = (folder: FolderWork) => !gone.has(`folder:${folder.path}`)
      state.work.folders = state.work.folders.filter(isLeft)
      for (const found of state.work.chosen) found.folders = found.folders.filter(isLeft)
    }
    takeOff(items.filter((item) => item.file && gone.has(item.id)).map((item) => item.path))
    if (state.installed) state.installed = state.installed.filter((app) => !gone.has(`uninstall:${app.id}`))
    if (state.apps) state.apps = state.apps.filter((app) => !gone.has(`app:${app.pid}`))
  } catch { state.planFailed = true }
  // Only what the question named comes off; the rest of the plan stays ticked.
  for (const item of items) {
    if (item.app) state.ticked.delete(runOf(item.app))
    state.picked.delete(item.id)
    if (item.uninstall) state.uninstall.delete(item.uninstall.id)
    if (item.file) setTicked([item.file], false)
  }
  state.keptLeftovers.clear()
  measureAgain()
  state.measured = before ? await readAfter(before, items.some(({ app }) => app)) : null
  state.isRunningPlan = false
  void readAgain()
}

function noteCheck() {
  state.checkedAt = Date.now() / 1000
  if (!workFolders.value.some(({ path }) => path === state.workFolder)) state.workFolder = null
}

/** Only what is going on in the tasks. The sizes stay from the last full scan, so this takes seconds. */
export async function checkWork() {
  if (!state.work || state.scanStep || state.isScanning || state.isRunningPlan) return
  state.isScanning = true
  state.scanFailed = false
  try {
    const found = await checkTasks(state.searchesHome, [...state.chosenRoots])
    Object.assign(state.work, found)
    noteCheck()
    void loadPulls()
  } catch { state.scanFailed = true }
  state.isScanning = false
}

export async function refreshDocker() {
  if (!state.cleanable || state.isReadingDocker || state.isRunningPlan) return
  state.isReadingDocker = true
  state.dockerFailed = false
  try {
    const docker = await readDocker()
    if (state.cleanable) state.cleanable.docker = docker
  } catch { state.dockerFailed = true }
  state.isReadingDocker = false
}

export async function rescan() {
  if (state.scanStep || state.isScanning || state.isRunningPlan) return
  state.isScanning = true
  state.scanFailed = false
  state.scanStep = 'projects'
  try {
    state.work = await scanWork(state.searchesHome, [...state.chosenRoots])
    noteCheck()
    // The scan does not wait for GitHub.
    void loadPulls()
    state.scanStep = 'sizes'
    state.cleanable = await scanClean()
    state.scannedAt = Date.now()
  } catch { state.scanFailed = true }
  state.isScanning = false
  state.scanStep = 'apps'
  await refreshInstalled()
  state.scanStep = null
}

/** Everything again, the folders on the disk map included. Only reads. */
export async function scanSystem() {
  if (state.scanStep || state.isScanning || state.isScanningSystem || state.isRunningPlan) return
  state.isScanningSystem = true
  await rescan()
  state.scanStep = 'folders'
  if (disk.drive) { close(); disk.drive = '' }
  await measure()
  state.scanStep = null
  // Long enough to read the results before the score comes back.
  await new Promise((done) => setTimeout(done, 2000))
  state.isScanningSystem = false
}

/** Opens a screen and reads what it needs. */
export function go(section: Section) {
  dismissResults()
  if (section === 'optimize' || section === 'overview') void refreshApps()
  if (section === 'optimize') void refreshStartup()
  if (section === 'uninstall' && !state.installed) void refreshInstalled()
  state.openedWork = null
  state.workFilter = 'all'
  state.openedClean = null
  state.opensDocker = false
  state.cleanPart = 'all'
  closeFolders()
  state.section = section
}

/** Goes to where something in the plan lives. */
export function openItem(item: PlanItem) {
  if (item.app) go('optimize')
  else if (item.uninstall) go('uninstall')
  else if (item.work) openWorkPage(item.work.worktree.path)
  else if (item.folder) openWorkPage(item.folder.path)
  else if (item.file) { go('work'); openFolder(parentOf(item.file.path)) }
  else if (item.thing || isDocker(item)) { go('clean'); state.opensDocker = true }
  else { go('clean'); state.openedClean = item.id }
}
export function openFinishedTasks() {
  go('clean')
  state.cleanPart = 'finished'
}

export function openWorkPage(path: string) {
  state.section = 'work'
  closeFolders()
  const isTask = state.work?.items.some((item) => item.worktree.path === path)
  state.openedWork = isTask ? path : null
  if (!isTask) openFolder(path)
}

function saveScope() {
  localStorage.setItem('searchesHome', state.searchesHome ? 'yes' : 'no')
  localStorage.setItem('workFolders', JSON.stringify(state.chosenRoots))
}
/** Waits for a running scan, which still used the old folders. */
async function rescanScope() {
  saveScope()
  while (state.scanStep || state.isScanning || state.isScanningSystem || state.isRunningPlan) await new Promise((done) => setTimeout(done, 300))
  await rescan()
}
/** Empty when the user cancels. */
const askFolders = () => chooseFolders(tr('Nothing is deleted unless you tick it and confirm', 'Tidak ada yang dihapus kecuali kamu centang dan konfirmasi'), tr('Check this folder', 'Cek folder ini'))

export async function chooseMore() {
  const more = (await askFolders()).filter((path) => !state.chosenRoots.some((root) => sameFolder(root, path)))
  if (!more.length) return
  state.chosenRoots.push(...more)
  await rescanScope()
}
/** Prune stops checking it. The folder itself stays where it is. */
export function stopChecking(root: string) {
  state.chosenRoots = state.chosenRoots.filter((path) => path !== root)
  // Its tasks came from this folder alone.
  if (state.searchesHome) saveScope()
  else void rescanScope()
}
export function setSearchesHome(searches: boolean) {
  state.searchesHome = searches
  void rescanScope()
}
export async function startWithFolders() {
  const folders = await askFolders()
  if (!folders.length) return
  state.chosenRoots = folders
  state.searchesHome = false
  start()
}

export function start() {
  saveScope()
  localStorage.setItem('hasStarted', 'yes')
  state.hasStarted = true
  void import('./tour').then(({ firstScan }) => firstScan())
}

/** Only while someone looks at the list, or ticked something on it. */
export async function watchApps() {
  if (!document.hidden && state.hasStarted && !state.isRunningPlan && (state.section === 'optimize' || state.section === 'overview' || state.ticked.size)) await refreshApps()
  setTimeout(watchApps, 3000)
}

export async function refreshApps() {
  const apps = await openApps().catch(() => null)
  // A list from before the plan would bring back what it closed.
  if (state.isRunningPlan) return
  state.appsFailed = !apps
  if (apps) state.apps = apps
}

export const HISTORY = 5 * 60_000

export async function watchUsage() {
  const before = state.reading?.cpu
  state.reading = await readUsage().catch(() => null)
  if (state.reading) {
    const at = Date.now()
    state.memoryHistory = [...state.memoryHistory.filter((sample) => at - sample.at <= HISTORY), { at, used: state.reading.usage.memoryUsed }]
    const cpu = state.reading.cpu
    if (before && cpu && cpu.total > before.total) {
      const share = Math.min(Math.max((cpu.busy - before.busy) / (cpu.total - before.total), 0), 1)
      state.cpuHistory = [...state.cpuHistory.filter((sample) => at - sample.at <= HISTORY), { at, share }]
    }
  }
  setTimeout(watchUsage, 2000)
}
