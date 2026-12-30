import type { Device, DiskState, DockerContents, DockerEntry, DockerThing, RunningServer, StartupItem,
  Category, ChosenFolder, Cleanable, CommitDetails, CommitFile, DiffLine, DiskContents, DiskFolder, DiskPart, Drive, BranchLine, GitBranch, GitCommit, GitCopy,
  FolderContents, FolderEntry, FolderWork, GitHistory, GitOutcome, GitRef, GraphRow, InstalledApp, LocalKind, OpenApp, OwnPullRequest, PullProblem, PullRequest, Pulls, Ran, Reading, State, Work, WorkDetails, WorkItem,
} from './api'
import { isLinux } from './system'

const GB = 1_073_741_824
const GiB = 1_073_741_824
const day = 86_400

function task(repo: string, branch: string, hours: number, category: Category, state: State, more: Partial<WorkItem> = {}): WorkItem {
  return {
    repo: `C:\\Users\\dina\\Code\\${repo}`,
    worktree: { path: `C:\\Users\\dina\\Code\\${repo}-${branch.split('/').pop()}`, head: 'a1b2c3d', branch, isMain: false, isLocked: false },
    state, category, uncommittedFiles: 0, lastCommit: Date.now() / 1000 - hours * 3600, localOnlyFiles: [], runningProgram: null, createdAt: Date.now() / 1000 - hours * 3600, hasOnlyMainFiles: false, holder: null, ownBranch: null, servers: [], pullRequest: null, ...more,
  }
}

/** Different at every reading, so the small graphs have something to draw. */
let readings = 0
let busy = 0
let closed = 0
const readUsage = (): Reading => {
  const wave = 0.28 + 0.16 * Math.sin(readings / 5) + 0.08 * Math.sin(readings * 1.7)
  busy += wave
  readings++
  return { ...usage, usage: { ...usage.usage, memoryUsed: (11.2 + Math.sin(readings / 9)) * GiB - closed }, cpu: { busy, total: readings } }
}
const usage: Reading = {
  cpu: null,
  usage: { memoryUsed: 11.2 * GiB, memoryTotal: 16 * GiB, swapUsed: 2.4 * GiB, swapTotal: 8 * GiB, diskFree: 26 * GB, diskTotal: 238 * GB },
  health: { value: 84, level: 'healthy', problems: ['disk'] },
}

const ago = (hours: number) => Date.now() / 1000 - hours * 3600
const folder = (path: string, bytes: number, files: [string, number][], isLoose = false): FolderWork => {
  const changed = files.map(([path, hours]) => ({ path, changedAt: ago(hours) }))
  return { path: `C:\\Users\\dina\\${path}`, isLoose, bytes: bytes * GB, files: changed, latest: changed[0]! }
}

const mainOf = (repo: string, hours: number, uncommittedFiles = 0): WorkItem => {
  const item = task(repo, 'main', hours, 'active', { kind: 'main' }, { uncommittedFiles })
  return { ...item, worktree: { ...item.worktree, path: item.repo, isMain: true } }
}
const onMerged = (item: WorkItem, branch: string): WorkItem => ({ ...item, worktree: { ...item.worktree, branch }, ownBranch: { kind: 'merged', into: 'origin/main' } })
const serves = (kind: string | null, port: number, folder: string, hours: number, starter: RunningServer['starter'], name = 'node'): RunningServer =>
  ({ pid: port, name, folder, ports: [port], startedAt: ago(hours), memory: (180 + port % 90) * 1_048_576, kind, starter })
/** Projects for others, in a folder of their own. */
const forClients = (item: WorkItem): WorkItem => ({ ...item, repo: item.repo.replace('\\Code\\', '\\Clients\\'), worktree: { ...item.worktree, path: item.worktree.path.replace('\\Code\\', '\\Clients\\') } })
const work: Work = {
  chosen: [],
  places: ['Downloads', 'Documents', 'Desktop'].map((name) => `C:\\Users\\dina\\${name}`),
  folders: [
    folder('Documents\\Campaign photos', 2.7, [['selection\\poster-final.psd', 5], ['selection\\poster-draft.psd', 29], ['raw\\DSC_0412.jpg', 77]]),
    folder('Documents\\Thesis', 0.24, [['chapter-3.docx', 22], ['sources.xlsx', 50]]),
    folder('Desktop', 0.41, [['budget 2027.xlsx', 9], ['screen recording.mp4', 31]], true),
    folder('Downloads\\old-website', 0.9, [['index.html', 24 * 19]]),
  ],
  hasGithub: true,
  repos: ['C:\\Users\\dina\\Code\\web-shop', 'C:\\Users\\dina\\Code\\gift-cards', 'C:\\Users\\dina\\Code\\travel-blog', 'C:\\Users\\dina\\Clients\\bakery-site'],
  items: [
    mainOf('web-shop', 3, 1), onMerged(mainOf('gift-cards', 80), 'feat/gift-messages'), { ...mainOf('travel-blog', 1500), servers: [serves('Vite', 4321, 'C:\\Users\\dina\\Code\\travel-blog', 5, 'terminal')] },
    task('web-shop', 'feat/one-page-checkout', 2, 'active', { kind: 'unmerged', ahead: 3 }, { uncommittedFiles: 2, runningProgram: 'node', servers: [serves('Next.js', 3000, 'C:\\Users\\dina\\Code\\web-shop-one-page-checkout', 1, 'claude')] }),
    task('travel-blog', 'feat/dark-mode', 26, 'active', { kind: 'unmerged', ahead: 1 }),
    task('web-shop', 'feat/search-filters', 74, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'fix/invoice-total', 146, 'done', { kind: 'merged', into: 'main' }),
    task('travel-blog', 'feat/photo-gallery', 190, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'feat/coupon-codes', 125, 'needsCheck', { kind: 'merged', into: 'main' }, { localOnlyFiles: ['.env', '.output/', 'dev.db', 'notes.txt'] }),
    task('travel-blog', 'feat/trip-map', 160, 'needsCheck', { kind: 'merged', into: 'main' }, { localOnlyFiles: ['.output/', 'test-results/'] }),
    forClients(task('bakery-site', 'feat/opening-hours', 150, 'needsCheck', { kind: 'noCommits' }, { createdAt: ago(146) })),
    forClients(task('bakery-site', 'fix/menu-prices', 52, 'needsCheck', { kind: 'noCommits' }, { uncommittedFiles: 4, hasOnlyMainFiles: true })),
    { ...forClients(mainOf('bakery-site', 52)), servers: [serves('ngrok', 4040, 'C:\\Users\\dina\\Clients\\bakery-site', 49, 'terminal', 'ngrok')] },
  ],
}

const github = (repo: string, number: number) => `https://github.com/dina/${repo}/pull/${number}`
const pull = (repo: string, number: number, more: Partial<PullRequest>): PullRequest => ({ number, url: github(repo, number), state: 'open', isApproved: false, changesRequested: false, hasFailedChecks: false, head: 'a1b2c3d', base: 'main', isInMain: false, ...more })
const pullOf: Record<string, PullRequest> = {
  'feat/one-page-checkout': pull('web-shop', 48, {}), 'feat/dark-mode': pull('travel-blog', 17, { isApproved: true }), 'fix/invoice-total': pull('web-shop', 45, { state: 'merged', isInMain: true }),
}
const own = (project: string, number: number, title: string, hours: number, stage: OwnPullRequest['stage'], trouble: OwnPullRequest['trouble'] = null): OwnPullRequest => ({ number, title, project, url: github(project, number), date: ago(hours), stage, trouble })
const ownPulls = [
  own('web-shop', 44, 'Fix rounding in the cart', 30, 'needsYou', 'failedChecks'), own('travel-blog', 17, 'Add a dark mode', 20, 'ready'), own('web-shop', 48, 'Checkout on one page', 2, 'waiting'),
  own('travel-blog', 18, 'Try a new map', 52, 'draft'), own('web-shop', 45, 'Correct the invoice total', 140, 'merged'), own('travel-blog', 15, 'Photo gallery', 160, 'merged'),
]
/** `?pulls=notInstalled`, `notSignedIn` or `unreadable` shows what goes wrong. */
const pullTrouble = new URLSearchParams(location.search).get('pulls')
const pullsWith = (isOn: boolean) => (): Pulls => {
  const problem: PullProblem | null = !isOn || !pullTrouble ? null : pullTrouble === 'unreadable' ? { kind: 'unreadable', names: ['web-shop'] } : { kind: pullTrouble as 'notInstalled' | 'notSignedIn' }
  return { tasks: work.items.map((item) => ({ path: item.worktree.path, category: item.category, pullRequest: isOn && !problem ? pullOf[item.worktree.branch ?? ''] ?? null : null })), own: isOn && !problem ? ownPulls : null, problem }
}
const localKinds: Record<string, LocalKind> = { '.env': 'settings', '.output/': 'rebuilt', 'test-results/': 'rebuilt', 'dev.db': 'database' }
const workDetails = ({ path }: { path: string }): WorkDetails => {
  const item = work.items.find((item) => item.worktree.path === path)
  if (!item) throw new Error('that task was not in the last scan')
  const files: WorkDetails['files'] = [{ path: 'src/checkout/Summary.vue', kind: 'changed' }, { path: 'src/checkout/address.ts', kind: 'added' }]
  return {
    commits: item.state.kind === 'unmerged' ? ['Show the total while typing', 'Put address and payment on one page', 'Start the new checkout'].slice(0, item.state.ahead ?? 0).map((subject, index) => ({ hash: `a1b2c3${index}`, date: ago(2 + index * 9), subject })) : [],
    files: item.uncommittedFiles ? files : [], localFiles: (item.localOnlyFiles ?? []).map((path) => ({ path, kind: localKinds[path] ?? 'unknown' })), programs: item.uncommittedFiles ? ['node'] : [], createdAt: ago(24 * 9),
  }
}

const local = 'C:\\Users\\dina\\AppData\\Local'
const entry = (name: string, detail: string, bytes: number, more: Partial<DockerEntry> = {}): DockerEntry => ({ name, detail, bytes: bytes * GB, isInUse: false, canGo: false, thing: null, ...more })
const free = (kind: DockerThing['kind'], name: string, detail: string, bytes: number) => entry(name, detail, bytes, { thing: { kind, id: name, name, bytes: bytes * GB } })
const docker: DockerContents = {
  builds: [entry('[build 4/6] RUN pnpm install', '2 days ago', 4.1, { canGo: true }), entry('[build 2/6] COPY . .', '2 days ago', 2.3, { canGo: true })],
  images: [entry('', '3 weeks ago', 2.2, { canGo: true }), free('image', 'node:24', '6 weeks ago', 1.1), entry('postgres:17', '5 weeks ago', 0.4, { isInUse: true })],
  containers: [entry('shop-db', 'Up 3 hours', 0.1, { isInUse: true }), free('container', 'blog-preview', 'Exited (0) 3 weeks ago', 0.05)],
  volumes: [entry('shop_database', '', 2.8, { isInUse: true }), free('volume', 'old_uploads', '', 1.6), free('volume', 'f3a91c07'.repeat(8), '', 0.3)],
}

const clean: Cleanable = {
  docker,
  worktrees: work.items.map((item, index) => ({ path: item.worktree.path, bytes: [3.2, 1.1, 2.1, 0.8, 1.4, 0.9, 0.6, 0.3, 0.2, 0.4, 0.5][index]! * GB })),
  caches: [
    { id: 'gradle', isTool: true, startsTicked: true, name: 'Gradle', path: 'C:\\Users\\dina\\.gradle\\caches', bytes: 3.1 * GB },
    { id: 'npm', isTool: true, startsTicked: true, name: 'npm', path: `${local}\\npm-cache\\_cacache`, bytes: 1.8 * GB },
    { id: 'docker:buildCache', isTool: true, startsTicked: true, name: 'Docker', path: '', bytes: 6.4 * GB },
    { id: 'docker:images', isTool: true, startsTicked: false, name: 'Docker', path: '', bytes: 2.2 * GB },
    { id: 'chrome', isTool: false, startsTicked: true, name: 'Google Chrome', path: `${local}\\Google\\Chrome\\User Data`, bytes: 0.7 * GB },
    { id: 'temp', isTool: false, startsTicked: true, name: 'Temp', path: `${local}\\Temp`, bytes: 0.4 * GB },
  ],
}

const open = (pid: number, name: string, memory: number, idleMinutes: number, more: Partial<OpenApp> = {}): OpenApp =>
  ({ pid, name, startedAt: 1, memory: memory * GiB, program: null, isInFront: false, wasUsed: true, idleSeconds: idleMinutes * 60, ...more })
const apps = [
  open(11, 'Google Chrome', 3.1, 0, { isInFront: true }), open(12, 'Visual Studio Code', 1.9, 4), open(13, 'Figma', 1.2, 96),
  open(14, 'Windows Terminal', 0.8, 12, { program: 'node' }), open(15, 'Slack', 0.62, 41), open(16, 'Spotify', 0.38, 185, { wasUsed: false }), open(17, 'Microsoft Word', 0.29, 8),
]

const program = (name: string, appBytes: number, leftoverBytes: number, days: number, evidence: InstalledApp['evidence'], isRunning = false, blocker: InstalledApp['blocker'] = null): InstalledApp => ({
  id: `pc64:${name}`, name, publisher: null, installedAt: Date.now() / 1000 - (days + appBytes * 90 + 3) * day, leftoverSizes: leftoverBytes ? [leftoverBytes * GB * 0.8, leftoverBytes * GB * 0.2] : [], lastSign: evidence && Date.now() / 1000 - days * day, evidence, leftovers: leftoverBytes ? [`C:\\Users\\dina\\AppData\\Roaming\\${name}`, `C:\\Users\\dina\\AppData\\Local\\${name}`] : [],
  appBytes: appBytes * GB, leftoverBytes: leftoverBytes * GB, isRunning, blocker, isRare: !isLinux && days > 90 && !!evidence && !isRunning,
})
const installed = [
  program('Android Studio', 3.4, 1.1, 212, 'opened'), program('Blender', 1.3, 0.2, 154, 'opened'), program('OBS Studio', 0.5, 0.1, 131, 'dataChanged'), program('Google Chrome', 0.8, 0, 0, 'opened', true),
  program('Visual Studio Code', 0.5, 0.6, 1, 'opened'), program('VLC media player', 0.2, 0, 20, 'installed'), program('Printer tools', 0.09, 0, 0, null, false, 'noUninstaller'), program('Small tool', 0, 0, 40, 'installed'),
]

const starts = (name: string, maker: string | null, more: Partial<StartupItem> = {}): StartupItem =>
  ({ id: `user:${name}`, name, maker, command: `"C:\\Program Files\\${name}\\${name}.exe" --background`, file: `C:\\Program Files\\${name}\\${name}.exe`, isMissing: false, isForEveryone: false, isOn: true, ...more })
const startup = [
  starts('Discord', 'Discord Inc.'), starts('Microsoft OneDrive', 'Microsoft Corporation'), starts('NVIDIA Broadcast', 'NVIDIA Corporation', { isForEveryone: true }), starts('Old Updater', null, { file: null, isMissing: true }),
  starts('Spotify', 'Spotify AB', { isOn: false }), starts('Steam', 'Valve Corporation'),
]
const device: Device = { model: 'Acer Swift Go 14', processor: 'Intel Core Ultra 7 155H', threads: 22, graphics: ['Intel Arc Graphics'], system: 'Windows 11 Home 25H2' }
const diskStates: DiskState[] = [{ path: 'C:\\', kind: 'SSD', health: 'good', celsius: 41 }, { path: 'D:\\', kind: 'SSD', health: 'good', celsius: null }]

const removed = new Set<string>()
const home = 'C:\\Users\\dina'
type Made = [name: string, kind: FolderEntry['kind'], gigabytes: number, days: number, more?: Partial<FolderEntry>]
const made: Record<string, Made[]> = {
  Downloads: [
    ['GIMP Setup 3.0.exe', 'installer', 0.33, 40], ['Zoom Installer.exe', 'installer', 0.09, 160], ['Blender 4.5.msi', 'installer', 0.36, 88], ['Steam Setup.exe', 'installer', 0.01, 300],
    ['family video (1).mp4', 'video', 1.4, 20, { twin: `${home}\\Downloads\\family video.mp4` }], ['invoice 0412 (1).pdf', 'document', 0.004, 12, { twin: `${home}\\Downloads\\invoice 0412.pdf` }],
    ['holiday photos.zip', 'archive', 2.1, 70, { group: 'unpacked' }], ['fonts pack.zip', 'archive', 0.2, 41, { group: 'unpacked' }],
    ['family video.mp4', 'video', 1.4, 20], ['holiday photos', 'folder', 2.3, 69, { fileCount: 412 }], ['old-website', 'folder', 0.9, 19, { fileCount: 1240, blocker: 'project' }], ['lecture recording.mp4', 'video', 3.2, 260], ['course material', 'folder', 1.8, 310, { fileCount: 96 }],
    ...['beach', 'market', 'temple', 'coffee', 'street', 'garden'].map((name, index): Made => [`${name}.jpg`, 'picture', 0.006 + index / 900, 5 + index * 3]), ['invoice 0412.pdf', 'document', 0.004, 12], ['notes.txt', 'document', 0.001, 2], ['backup.bak', 'other', 0.7, 400],
  ],
  Documents: [['Campaign photos', 'folder', 2.7, 0.2, { fileCount: 188 }], ['Thesis', 'folder', 0.24, 1, { fileCount: 23 }], ['Taxes 2024.pdf', 'document', 0.012, 420], ['Family archive', 'folder', 5.1, 700, { fileCount: 902, blocker: 'cloud' }], ['budget.xlsx', 'document', 0.002, 9]],
  Desktop: [...[34, 41, 52, 66, 90].map((days, index): Made => [`Screenshot 2026-0${9 - index}-1${index}.png`, 'picture', 0.004, days, { group: 'screenshot' }]), ['screen recording.mp4', 'video', 0.35, 1.3], ['budget 2027.xlsx', 'document', 0.001, 0.4]],
}
/** Grouped the way the core does it. */
const readFolder = ({ path }: { path: string }): FolderContents => {
  const entries = (made[path.split('\\').pop()!] ?? [['one.jpg', 'picture', 0.4, 30], ['two.jpg', 'picture', 0.3, 31], ['draft.docx', 'document', 0.01, 3]]).map(([name, kind, gigabytes, days, more]): FolderEntry => ({
    path: `${path}\\${name}`, kind, bytes: gigabytes * GB, touchedAt: Math.floor(Date.now() / 1000 - days * day), fileCount: null, twin: null, blocker: null,
    group: more?.blocker ? 'rest' : kind === 'installer' ? 'installer' : more?.twin ? 'twin' : days > 180 ? 'untouched' : 'rest', ...more,
  }))
  return { path, isReadable: true, entries: entries.filter((entry) => !removed.has(entry.path)).sort((a, b) => b.bytes - a.bytes) }
}
/** A made-up landscape in the colours of the name. */
const thumbnail = ({ path }: { path: string }) => {
  const [width, height] = [192, 144]
  const seed = [...path].reduce((sum, letter) => (sum * 31 + letter.charCodeAt(0)) % 997, 7)
  if (/\.(pdf|docx|xlsx|txt)$/.test(path)) return new ArrayBuffer(0)
  const bytes = new Uint8ClampedArray(8 + width * height * 4)
  new DataView(bytes.buffer).setUint32(0, width, true)
  new DataView(bytes.buffer).setUint32(4, height, true)
  for (let at = 0; at < width * height; at++) {
    const [x, y] = [at % width, Math.floor(at / width)]
    const hill = 80 + 18 * Math.sin(x / 23 + seed) + 9 * Math.sin(x / 9 + seed * 2)
    const isSun = Math.hypot(x - 40 - seed % 110, y - 38) < 15
    const tone = isSun ? [255, 236, 190] : y > hill + 26 ? [40 + seed % 60, 88 + seed % 40, 78] : y > hill ? [86 + seed % 70, 128 + seed % 30, 100] : [236 - y / 2 - seed % 60, 178 + y / 3, 196 + seed % 50]
    bytes.set([...tone, 255], 8 + at * 4)
  }
  return bytes.buffer
}

/** Deletes nothing: it only answers what the core would say. */
const run = ({ chosen: { worktrees, tasks, folders, files, caches, close, uninstall, docker: things } }: { chosen: { docker: { kind: string; id: string }[]; worktrees: string[]; tasks: string[]; folders: string[]; files: { path: string; bytes: number }[]; caches: string[]; close: { pid: number }[]; uninstall: { id: string; leftovers: string[] }[] } }): Ran[] => [
  ...installed.flatMap((app) => uninstall.filter(({ id }) => id === app.id).map(({ leftovers }) => ({ ...app, leftovers }))).map((app): Ran => ({ id: `uninstall:${app.id}`, outcome: app.name === 'Blender'
    ? { kind: 'skipped', reason: 'notRemoved' } : { kind: 'done', freed: app.appBytes, note: app.leftovers.length ? { kind: 'leftoversMoved', count: app.leftovers.length } : null } })),
  ...apps.filter((app) => close.some(({ pid }) => pid === app.pid)).map((app): Ran => app.name === 'Microsoft Word'
    ? { id: `app:${app.pid}`, outcome: { kind: 'skipped', reason: 'stillOpen' } }
    : (closed += app.name === 'Slack' ? 0 : app.memory, { id: `app:${app.pid}`, outcome: { kind: 'done', freed: app.name === 'Slack' ? app.memory * 0.3 : app.memory, note: app.name === 'Slack' ? { kind: 'helpersRunning', count: 2 } : null } })),
  ...clean.worktrees.filter((item) => worktrees.includes(item.path)).map((item, index): Ran => index === 1
    ? { id: item.path, outcome: { kind: 'skipped', reason: 'filesOpen' } }
    : { id: item.path, outcome: { kind: 'done', freed: item.bytes, note: null } }),
  ...clean.worktrees.filter((item) => tasks.includes(item.path)).map((item): Ran => ({ id: `task:${item.path}`, outcome: { kind: 'done', freed: item.bytes, note: { kind: 'branchKept' } } })),
  ...[...work.folders, ...chosenFolders].filter((item) => folders.includes(item.path)).map((item): Ran => ({ id: `folder:${item.path}`, outcome: { kind: 'done', freed: item.bytes, note: null } })),
  ...files.map((file, index): Ran => (removed.add(file.path), { id: `file:${file.path}`, outcome: index === 1 && files.length > 3 ? { kind: 'skipped', reason: 'twinGone' } : { kind: 'done', freed: file.bytes, note: null } })),
  ...[...docker.containers, ...docker.volumes, ...docker.images].flatMap(({ thing }) => thing && things.some(({ kind, id }) => kind === thing.kind && id === thing.id) ? [thing] : [])
    .map((thing): Ran => ({ id: `thing:${thing.kind}:${thing.id}`, outcome: { kind: 'done', freed: thing.bytes ?? 0, note: { kind: 'insideDocker' } } })),
  ...clean.caches.filter((item) => caches.includes(item.id)).map((item): Ran => ({ id: item.id, outcome: { kind: 'done', freed: item.bytes, note: item.id.startsWith('docker:') ? { kind: 'insideDocker' } : null } })),
]

const shop = 'C:\\Users\\dina\\Code\\web-shop'
const blog = 'C:\\Users\\dina\\Code\\travel-blog'
const hash = (index: number) => index.toString(16).padStart(2, '0').repeat(20)

const branch = (name: string): GitRef => ({ name, kind: 'branch' })
const remote = (name: string): GitRef => ({ name, kind: 'remote' })
const tag = (name: string): GitRef => ({ name, kind: 'tag' })

function commit(index: number, subject: string, parents: number[], refs: GitRef[], days: number, author = 'Dina Putri'): GitCommit {
  return { hash: hash(index), parents: parents.map(hash), author, date: Date.now() / 1000 - days * day, subject, refs, fileCount: null }
}

/** The core's own lane reader, for the made-up commits. */
function graph(commits: { hash: string; parents: string[] }[]): GraphRow[] {
  const lanes: (string | null)[] = []
  const free = () => { const gap = lanes.indexOf(null); return gap >= 0 ? gap : lanes.push(null) - 1 }
  return commits.map(({ hash, parents }) => {
    const all = lanes.map((target, lane) => ({ target, lane }))
    const incoming = all.filter(({ target }) => target === hash).map(({ lane }) => lane)
    const passing = all.filter(({ target }) => target && target !== hash).map(({ lane }) => lane)
    const lane = incoming[0] ?? free()
    for (const end of incoming) lanes[end] = null
    const outgoing = parents.map((parent, index) => {
      const known = lanes.indexOf(parent)
      const target = index === 0 ? lane : known >= 0 ? known : free()
      lanes[target] = parent
      return target
    })
    return { lane, incoming, passing, outgoing }
  })
}

const shopCommits: GitCommit[] = [
  commit(1, "Merge branch 'feat/coupon-codes'", [2, 3], [branch('main')], 0.1),
  commit(2, 'Show the discount in the basket', [4], [], 0.4, 'Budi Santoso'),
  commit(3, 'Validate a coupon at checkout', [4], [branch('feat/coupon-codes')], 0.3, 'Budi Santoso'),
  commit(4, 'Keep the cart between visits', [5], [remote('origin/main')], 1.2),
  commit(5, 'Round prices before tax', [6], [tag('v1.2.1')], 2.4),
  commit(6, 'Send the receipt by email', [7], [], 3.1),
  commit(7, 'Add a second address step', [8], [], 4.6),
  commit(8, 'Load product images lazily', [9], [], 6.0),
  commit(9, 'Show sold-out sizes', [10], [], 8.3),
  commit(10, 'Ask for the size before adding', [11], [], 11.5),
  commit(11, 'Filter by price', [12], [], 15.2),
  commit(12, 'Sort the results by price', [13], [], 19.4),
  commit(13, 'Add the first checkout page', [14], [], 27.1),
  commit(14, 'Start the shop', [], [], 41.5),
  commit(15, 'Show the total while you type', [16], [branch('feat/one-page-checkout')], 0.08),
  commit(16, 'Put the address and payment on one page', [17], [], 0.9),
  commit(17, 'Move the basket next to the form', [4], [remote('origin/feat/one-page-checkout')], 1.1),
  commit(18, 'Copy a link to a product', [19], [remote('origin/share')], 5.2, 'Budi Santoso'),
  commit(19, 'Add share buttons', [8], [], 5.6, 'Budi Santoso'),
].sort((a, b) => b.date - a.date)

const blogCommits: GitCommit[] = [
  commit(1, 'Add tags to posts', [2], [branch('main')], 0.6),
  commit(2, 'Write about Yogyakarta', [3], [], 2.2),
  commit(3, 'Make the photo grid bigger', [4], [], 5.4),
  commit(4, 'Fix the date on the archive page', [5], [], 9.7),
  commit(5, 'Set up the build', [6], [], 16.3),
  commit(6, 'Add the first post', [7], [], 30.8),
  commit(7, 'Start the blog', [], [], 44.0),
  commit(8, 'Follow the dark mode of Windows', [2], [branch('feat/dark-mode')], 1.1),
].sort((a, b) => b.date - a.date)

const histories: Record<string, GitCommit[]> = { [shop]: shopCommits, [blog]: blogCommits }

/** Path, added and removed lines for each commit, by its number. */
type Change = [path: string, added: number, removed: number]
const shopChanges: Change[][] = [
  [['src/checkout/Coupon.svelte', 34, 0], ['src/checkout/Basket.svelte', 6, 2]],
  [['src/checkout/Basket.svelte', 12, 3]],
  [['src/checkout/Coupon.svelte', 41, 0]],
  [['src/checkout/store.ts', 24, 6]],
  [['src/checkout/total.ts', 8, 5]],
  [['src/email/Receipt.ts', 63, 0], ['src/email/Receipt.test.ts', 22, 0]],
  [['src/checkout/Address.svelte', 31, 4]],
  [['src/media/lazy.ts', 17, 1]],
  [['src/catalog/Size.svelte', 26, 0]],
  [['src/catalog/SizePicker.svelte', 45, 9]],
  [['src/catalog/Filter.ts', 38, 2]],
  [['src/catalog/Sort.ts', 19, 7]],
  [['src/checkout/Checkout.svelte', 88, 0], ['src/routes.ts', 3, 1]],
  [['package.json', 26, 0], ['README.md', 14, 0], ['src/App.svelte', 12, 0]],
  [['src/checkout/Total.svelte', 27, 6]],
  [['src/checkout/Checkout.svelte', 52, 38], ['src/checkout/Address.svelte', 14, 9], ['src/checkout/Payment.svelte', 11, 4]],
  [['src/checkout/Basket.svelte', 18, 12], ['src/checkout/layout.css', 23, 5]],
  [['src/catalog/Share.svelte', 16, 1]],
  [['src/catalog/Share.svelte', 33, 0], ['src/catalog/Product.svelte', 4, 0]],
]
const blogChanges: Change[][] = [
  [['src/tags.ts', 21, 0], ['src/Post.svelte', 9, 2]],
  [['content/yogyakarta.md', 64, 0]],
  [['src/Gallery.svelte', 18, 11]],
  [['src/Archive.svelte', 4, 4]],
  [['vite.config.ts', 15, 0], ['package.json', 21, 0]],
  [['content/hello.md', 38, 0]],
  [['README.md', 6, 0]],
  [['src/theme.css', 31, 8], ['src/App.svelte', 5, 1]],
]
const changes: Record<string, Change[][]> = { [shop]: shopChanges, [blog]: blogChanges }

const bodies: Record<string, string> = {
  [hash(1)]: 'The coupon branch was tested by Budi.\nIt works with the one-page checkout.',
  [hash(6)]: 'Sent through the mail queue, so the checkout does not wait for the server.',
}

const copies: Record<string, GitCopy> = {
  [shop]: {
    branch: 'main', head: hash(1), ahead: 3, behind: 0, remote: 'origin', isPublished: true, author: 'Dina Putri <dina@example.com>',
    isUnfinished: false, mainBranch: 'main', canRequest: true,
    files: [
      { path: 'src/checkout/Basket.svelte', kind: 'changed', mayHoldSecrets: false },
      { path: 'src/checkout/Coupon.svelte', kind: 'added', mayHoldSecrets: false },
      { path: '.env', kind: 'changed', mayHoldSecrets: true },
      { path: 'src/old/Cart.ts', kind: 'deleted', mayHoldSecrets: false },
    ],
  },
  [blog]: {
    branch: 'main', head: hash(1), ahead: 0, behind: 0, remote: null, isPublished: false, author: 'Dina Putri <dina@example.com>', files: [],
    isUnfinished: false, mainBranch: 'main', canRequest: false,
  },
  [`${shop}-one-page-checkout`]: {
    branch: 'feat/one-page-checkout', head: hash(15), ahead: 2, behind: 0, remote: 'origin', isPublished: true, author: 'Dina Putri <dina@example.com>',
    isUnfinished: false, mainBranch: 'main', canRequest: true,
    files: [{ path: 'src/checkout/Payment.svelte', kind: 'changed', mayHoldSecrets: false }, { path: 'src/checkout/Total.svelte', kind: 'changed', mayHoldSecrets: false }],
  },
}

const branchLists: Record<string, GitBranch[]> = {
  [shop]: [
    { name: 'main', remote: null, folder: shop, date: Date.now() / 1000 - day * 0.1 },
    { name: 'feat/coupon-codes', remote: null, folder: `${shop}-coupon-codes`, date: Date.now() / 1000 - day * 0.3 },
    { name: 'feat/one-page-checkout', remote: null, folder: `${shop}-one-page-checkout`, date: Date.now() / 1000 - day * 0.1 },
    { name: 'share', remote: 'origin', folder: null, date: Date.now() / 1000 - day * 5.2 },
  ],
  [blog]: [
    { name: 'main', remote: null, folder: blog, date: Date.now() / 1000 - day * 0.6 },
    { name: 'feat/dark-mode', remote: null, folder: `${blog}-dark-mode`, date: Date.now() / 1000 - day * 1.1 },
  ],
}

/** Answers what the core would say, and refuses what it would refuse. */
function found(repo: string, hash: string) {
  const commit = histories[repo]?.find((commit) => commit.hash === hash)
  if (!commit) throw new Error('that is not a commit of this project')
  return { commit, index: parseInt(hash.slice(0, 2), 16) - 1 }
}

/** A commit and everything before it. */
function behind(repo: string, tip: string, seen = new Set<string>()) {
  if (seen.has(tip)) return seen
  seen.add(tip)
  for (const parent of found(repo, tip).commit.parents) behind(repo, parent, seen)
  return seen
}
const tipOf = (repo: string, name: string, remote: string | null) =>
  histories[repo]?.find((commit) => commit.refs.some((ref) => ref.name === (remote ? `${remote}/${name}` : name)))?.hash
const gitLines = ({ repo }: { repo: string }): BranchLine[] => {
  const main = behind(repo, tipOf(repo, 'main', null)!)
  return (branchLists[repo] ?? []).flatMap((branch) => {
    const tip = tipOf(repo, branch.name, branch.remote)
    return tip ? [{ ...branch, tip, ahead: [...behind(repo, tip)].filter((hash) => !main.has(hash)).length, isMain: branch.name === 'main' }] : []
  })
}

const filesOf = (repo: string, index: number): CommitFile[] =>
  (changes[repo]?.[index] ?? []).map(([path, added, removed]) => ({ path, oldPath: null, added, removed }))

const diffOf = (file: CommitFile): DiffLine[] => {
  const lines: DiffLine[] = [{ kind: 'same', text: 'export function total(items: Item[]): number {' }]
  for (let index = 0; index < Math.min(file.removed ?? 0, 4); index++) lines.push({ kind: 'removed', text: `  return items[${index}].price` })
  for (let index = 0; index < Math.min(file.added ?? 0, 6); index++) lines.push({ kind: 'added', text: `  sum += items[${index}].price ?? 0` })
  lines.push({ kind: 'same', text: '}' })
  return lines
}

const gitHistory = ({ repo, line, limit }: { repo: string; line: { tip: string; isOwn: boolean } | null; limit: number }): GitHistory => {
  const all = histories[repo]
  if (!all) throw new Error('git cannot read this project')
  const pushed = new Set(all.filter((commit) => commit.refs.some((ref) => ref.kind === 'remote')).flatMap((commit) => [...behind(repo, commit.hash)]))
  const unpushed = pushed.size ? all.map((commit) => commit.hash).filter((hash) => !pushed.has(hash)) : []
  const page = (list: GitCommit[], start: GitCommit | null = null): GitHistory => {
    const commits = list.slice(0, limit)
    const links = line ? commits.map((commit, index) => ({ hash: commit.hash, parents: [commits[index + 1] ?? start].flatMap((next) => (next ? [next.hash] : [])) })) : commits
    const rows = graph(start ? [...links, { hash: start.hash, parents: [] }] : links)
    return { commits, rows: rows.slice(0, commits.length), start: start && { commit: start, graph: rows.at(-1)! }, unpushed, hasMore: list.length > limit }
  }
  if (!line) return page(all)
  // The first parents, down to the main branch or to the very first commit.
  const main = behind(repo, tipOf(repo, 'main', null)!)
  const own: GitCommit[] = []
  let next: GitCommit | undefined = found(repo, line.tip).commit
  while (next && !(line.isOwn && main.has(next.hash))) {
    own.push(line.isOwn ? { ...next, fileCount: filesOf(repo, found(repo, next.hash).index).length } : next)
    const parent: string | undefined = next.parents[0]
    next = parent ? found(repo, parent).commit : undefined
  }
  return page(own, next ?? null)
}

const gitCommit = ({ repo, hash: wanted }: { repo: string; hash: string }): CommitDetails => {
  const { commit, index } = found(repo, wanted)
  const having = gitLines({ repo }).filter((line) => behind(repo, line.tip).has(commit.hash))
  return {
    branches: having.some((line) => line.isMain) ? ['main'] : having.map((line) => line.name),
    hash: commit.hash, author: commit.author, date: commit.date, subject: commit.subject, body: bodies[commit.hash] ?? '',
    isMerge: commit.parents.length > 1, files: filesOf(repo, index), page: null,
  }
}

const gitCommitDiff = ({ repo, hash: wanted, file }: { repo: string; hash: string; file: string }): DiffLine[] => {
  const { index } = found(repo, wanted)
  const changed = filesOf(repo, index).find((entry) => entry.path === file)
  if (!changed) throw new Error('that file is not in this commit')
  return diffOf(changed)
}

const copyOf = (folder: string) => copies[folder] ??= {
  branch: branchLists[shop]?.find((branch) => branch.folder === folder)?.name ?? 'feat/dark-mode', head: hash(3), ahead: 1, behind: 0, remote: 'origin', isPublished: false,
  author: 'Dina Putri <dina@example.com>', files: [], isUnfinished: false, mainBranch: 'main', canRequest: true,
}

/** Changes nothing but the made-up project on screen. */
const gitDone = (change: (copy: GitCopy, input: { files: string[]; branch: string; text: string }) => void) =>
  (input: { folder: string; files: string[]; branch: string; text: string }): GitOutcome => {
    change(copyOf(input.folder), input)
    return { kind: 'done' }
  }

const gitWorkingCopy = ({ repo }: { repo: string }): GitCopy => {
  const copy = structuredClone(copyOf(repo))
  if (!copy) throw new Error('git cannot read this folder')
  return copy
}

const gitFileDiff = ({ repo, path }: { repo: string; path: string }): DiffLine[] => {
  const file = copies[repo]?.files.find((entry) => entry.path === path)
  if (!file) throw new Error('that file has not changed')
  const added = file.kind === 'deleted' ? 0 : 12
  const removed = file.kind === 'added' ? 0 : 4
  return diffOf({ path: file.path, oldPath: null, added, removed })
}

const user = 'C:\\Users\\dina'
const programs = 'C:\\Program Files'
const programsX86 = 'C:\\Program Files (x86)'

const piece = (name: string, bytes: number, isFolder = true, isReadable = true): DiskPart => ({ name, bytes, isFolder, isReadable })
const place = (path: string, kind: DiskFolder['kind'], parts: DiskPart[], isReadable = true): DiskFolder => ({ path, kind, parts, isReadable })

/** The folders Windows fills on Dina's PC, biggest first. */
const map: DiskFolder[] = [
  place('C:\\Windows', 'data', [piece('WinSxS', 9.8 * GB), piece('System32', 6.4 * GB), piece('SoftwareDistribution', 4.9 * GB),
    piece('Installer', 3.1 * GB), piece('assembly', 2.0 * GB), piece('Fonts', 0.8 * GB)]),
  place(`${user}\\AppData\\Local`, 'data', [piece('Microsoft', 8.4 * GB), piece('Packages', 4.6 * GB), piece('Google', 3.2 * GB),
    piece('Programs', 2.1 * GB), piece('npm-cache', 1.8 * GB), piece('Temp', 1.3 * GB), piece('pip', 0.7 * GB), piece('pnpm', 0.5 * GB)]),
  place(programs, 'data', [piece('Microsoft Office', 4.2 * GB), piece('Adobe', 3.1 * GB), piece('VideoEditor', 2.9 * GB),
    piece('Docker', 2.4 * GB), piece('Common Files', 1.6 * GB), piece('Git', 0.4 * GB)]),
  place(`${user}\\Videos`, 'data', [piece('clips', 6.8 * GB), piece('travel', 4.4 * GB), piece('screen recordings', 1.2 * GB)]),
  place(`${user}\\Code`, 'data', [piece('web-shop', 6.2 * GB), piece('travel-blog', 2.4 * GB), piece('client-site', 1.1 * GB), piece('archive', 0.8 * GB)]),
  place('C:\\ProgramData', 'data', [piece('Microsoft', 4.8 * GB), piece('NVIDIA', 2.1 * GB), piece('Package Cache', 1.9 * GB), piece('Adobe', 0.9 * GB)]),
  place(`${user}\\Documents`, 'data', [piece('Projects', 4.2 * GB), piece('Invoices', 1.1 * GB), piece('design', 1.6 * GB), piece('notes.txt', 0.002 * GB, false)]),
  place(programsX86, 'data', [piece('Steam', 3.1 * GB), piece('Microsoft', 1.9 * GB), piece('Common Files', 1.4 * GB)]),
  place(`${user}\\AppData\\Roaming`, 'data', [piece('Code', 2.2 * GB), piece('Slack', 1.1 * GB), piece('discord', 0.9 * GB),
    piece('Postman', 0.6 * GB), piece('Notion', 0.3 * GB), piece('Microsoft', 0, true, false)]),
  place(`${user}\\.gradle`, 'tool', [piece('caches', 3.4 * GB), piece('wrapper', 0.9 * GB), piece('daemon', 0.3 * GB)]),
  place(`${user}\\Downloads`, 'data', [piece('installers', 1.8 * GB), piece('photos', 1.4 * GB), piece('invoice.pdf', 0.003 * GB, false), piece('setup.exe', 0.9 * GB, false)]),
  place(`${user}\\Pictures`, 'data', [piece('2025', 2.1 * GB), piece('screenshots', 1.4 * GB), piece('profile.png', 0.002 * GB, false)]),
  place(`${user}\\.cargo`, 'tool', [piece('registry', 2.1 * GB), piece('bin', 0.6 * GB), piece('git', 0.2 * GB)]),
]

/** `?drives=1` stands for a PC with one disk. */
const drives: Drive[] = [
  { path: 'C:\\', label: 'Windows', free: 26 * GB, total: 238 * GB, isSystem: true }, { path: 'D:\\', label: 'Data', free: 118.8 * GB, total: 931 * GB, isSystem: false },
].slice(0, Number(new URLSearchParams(location.search).get('drives') ?? 2))
const dataMap: DiskFolder[] = [
  place('D:\\Videos', 'data', [piece('Holiday', 212 * GB), piece('Raw', 164 * GB), piece('Exports', 48 * GB)]),
  place('D:\\Games', 'data', [piece('SteamLibrary', 231 * GB), piece('Saves', 1.2 * GB)]),
  place('D:\\Clients', 'data', [piece('Old photos', 3.4 * GB), piece('Proposal', 0.12 * GB)]),
  place('D:\\', 'data', [piece('backup.zip', 41 * GB, false), piece('notes.txt', 0.001 * GB, false)]),
]
const inside: Record<string, DiskPart[]> = {
  ...Object.fromEntries(map.map((folder) => [folder.path, folder.parts])),
  [`${user}\\Code\\web-shop`]: [piece('node_modules', 3.4 * GB), piece('dist', 1.8 * GB), piece('src', 0.9 * GB), piece('public', 0.1 * GB)],
  [`${user}\\Code\\travel-blog`]: [piece('node_modules', 1.6 * GB), piece('.git', 0.5 * GB), piece('content', 0.3 * GB)],
  [`${user}\\AppData\\Local\\Temp`]: [piece('chunk-4471.tmp', 0.4 * GB, false), piece('node-compile-cache', 0.3 * GB), piece('chrome_drag', 0.2 * GB)],
  [`${user}\\Documents\\Projects`]: [piece('web-shop', 2.6 * GB), piece('travel-blog', 1.1 * GB), piece('client-site', 0.5 * GB)],
  [`${user}\\.gradle\\caches`]: [piece('modules-2', 2.4 * GB), piece('jars-9', 0.6 * GB), piece('transforms-3', 0.4 * GB)],
  [programsX86 + '\\Steam']: [piece('steamapps', 2.9 * GB), piece('bin', 0.2 * GB)],
}

const diskContents = ({ path }: { path: string }): DiskContents => {
  const parts = inside[path]
  if (!parts) throw new Error('that folder was not in the last disk map')
  return { parts, isReadable: true }
}

const clients = 'D:\\Clients'
const inClients = (name: string, bytes: number, hours: number, file: string): FolderWork => {
  const latest = { path: file, changedAt: ago(hours) }
  return { path: name ? `${clients}\\${name}` : clients, isLoose: !name, bytes: bytes * GB, files: hours < 720 ? [latest] : [], latest }
}
const chosenFolders = [inClients('Proposal', 0.12, 7, 'draft.docx'), inClients('', 0.05, 30, 'notes.txt'), inClients('Old photos', 3.4, 2900, 'one.jpg')]
/** `?folders=gone` shows a disk that is not connected. */
const readChosen = (path: string): ChosenFolder => new URLSearchParams(location.search).get('folders') === 'gone'
  ? { path, isReachable: false, repos: [], folders: [] } : { path, isReachable: true, repos: work.repos, folders: chosenFolders }

/** `?slow=3000` makes each step of a scan take that long, to see how it looks. */
const pause = Number(new URLSearchParams(location.search).get('slow') ?? 0)
const slowly = (answer: unknown) => () => new Promise((done) => setTimeout(() => done(answer), pause))

const icon = () => (new URLSearchParams(location.search).has('icons')
  ? Uint8ClampedArray.from({ length: 64 * 64 * 4 }, (_, at) => [38, 122, 76, Math.hypot((at >> 2) % 64 - 31.5, (at >> 8) - 31.5) < 30 ? 255 : 0][at % 4]!).buffer : new ArrayBuffer(0))

export const answers: Record<string, unknown> = {
  read_usage: readUsage, scan_work: async ({ searchesHome, chosen }: { searchesHome: boolean; chosen: string[] }) => {
    await new Promise((done) => setTimeout(done, pause))
    return { ...work, folders: searchesHome ? work.folders : [], items: searchesHome || chosen.length ? work.items : [], chosen: chosen.map(readChosen), places: [...(searchesHome ? work.places : []), ...chosen] }
  },
  // `?folders=none` stands for cancelling.
  choose_folders: () => (new URLSearchParams(location.search).get('folders') === 'none' ? [] : [clients]),
  tools: [{ id: 'fork', name: 'Fork' }, { id: 'vscode', name: 'VS Code' }], open_with: null,
  scan_clean: slowly(clean), show_cache: null,
  read_cache: [{ name: 'modules-2', bytes: 1.9 * GB }, { name: 'jars-9', bytes: 0.8 * GB }, { name: '8.14', bytes: 0.4 * GB }],
  read_docker: () => docker,
  run_plan: run, read_folder: readFolder, show_entry: null, read_thumbnail: thumbnail,
  work_details: workDetails, load_pull_requests: pullsWith(true), forget_pull_requests: pullsWith(false), open_pull_request: null, open_work: null, open_server: null,
  check_work: () => new Promise((done) => setTimeout(() => done({ repos: work.repos, items: work.items }), 800)),
  read_drives: drives, read_disk_map: ({ drive }: { drive: string | null }) => slowly(drive ? dataMap : map)(), read_disk_contents: diskContents,
  git_lines: gitLines, git_history: gitHistory, git_open_commit: null, git_commit: gitCommit, git_commit_diff: gitCommitDiff,
  git_commit_files: gitDone((copy, { files }) => { copy.files = copy.files.filter((file) => !files.includes(file.path)); copy.ahead++ }),
  git_push: gitDone((copy) => { copy.ahead = 0; copy.isPublished = true }), git_update: gitDone((copy) => { copy.behind = 0 }),
  git_switch: gitDone((copy, { branch }) => { copy.branch = branch }), git_create_branch: gitDone((copy, { text }) => { copy.branch = text.trim().toLowerCase().replaceAll(' ', '-').replace(/[^a-z0-9/-]/g, '') }),
  git_open_request: null,
  // `?update=0.11.0` shows what a newer version looks like.
  app_version: '0.10.0', check_update: new URLSearchParams(location.search).get('update'), open_release_page: null,
  download_update: () => new Promise((_, refuse) => setTimeout(() => refuse('damaged'), 1500)), start_update: null,
  // `?icons=1` draws a disc, to see how a real icon sits.
  open_app_icon: icon, installed_icon: icon, startup_icon: icon,
  scan_startup: slowly(startup), open_startup_item: null, read_device: device, read_disk_states: diskStates,
  open_apps: apps, open_startup_list: null, scan_installed: slowly(installed), open_app_settings: null, open_feedback: null, open_support: null, send_feedback: ({ note }: { note: { text: string } }) => (note.text.includes('offline') ? 'offline' : 'sent'),
  git_working_copy: gitWorkingCopy, git_file_diff: gitFileDiff, git_branches: ({ repo }: { repo: string }) => branchLists[repo] ?? [],
}

/** The same made-up data as it would look on Linux, and back again for what the screens ask. */
const places: [string, string][] = [
  ['C:\\Users\\dina\\AppData\\Local', '/home/dina/.cache'], ['C:\\Users\\dina\\AppData\\Roaming', '/home/dina/.config'], ['C:\\Users\\dina', '/home/dina'],
  ['C:\\Program Files', '/opt'], ['C:\\ProgramData', '/var'], ['C:\\Windows', '/usr'], ['D:\\', '/media/dina/Data'], ['C:\\', '/'],
]
function mapped(value: unknown, change: (text: string) => string): unknown {
  if (typeof value === 'string') return change(value)
  if (Array.isArray(value)) return value.map((item) => mapped(item, change))
  if (value && typeof value === 'object' && !(value instanceof ArrayBuffer)) return Object.fromEntries(Object.entries(value).map(([name, item]) => [name, mapped(item, change)]))
  return value
}
export const asOnLinux = (value: unknown) => mapped(value, (text) => {
  const place = places.find(([windows]) => text.startsWith(windows))
  return (place ? text.replace(place[0], place[1]) : text).replace(/^(.*\\.*)$/, (path) => path.replaceAll('\\', '/')).replace(/^Windows 11.*/, 'Ubuntu 24.04 LTS').replace(/^Windows( Terminal)?$/, (_, app?: string) => app ? 'Terminal' : '')
})
export const asOnWindows = (value: unknown) => mapped(value, (text) => {
  const place = places.find(([, linux]) => text === linux || text.startsWith(linux === '/' ? linux : `${linux}/`))
  return place ? text.replace(place[1], place[0]).replaceAll('/', '\\') : text
})
