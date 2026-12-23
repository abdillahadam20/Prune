import type {
  Category, Cleanable, CommitDetails, CommitFile, DiffLine, DiskContents, DiskFolder, DiskPart, GitBranch, GitCommit, GitCopy,
  GitHistory, GitOutcome, GitRef, GraphRow, InstalledApp, OpenApp, Ran, Reading, State, Work, WorkItem,
} from './api'

const GB = 1_000_000_000
const GiB = 1_073_741_824
const day = 86_400

function task(repo: string, branch: string, hours: number, category: Category, state: State, more: Partial<WorkItem> = {}): WorkItem {
  return {
    repo: `C:\\Users\\dina\\Code\\${repo}`,
    worktree: { path: `C:\\Users\\dina\\Code\\${repo}-${branch.split('/').pop()}`, head: 'a1b2c3d', branch, isMain: false, isLocked: false },
    state, category, uncommittedFiles: 0, lastCommit: Date.now() / 1000 - hours * 3600, localOnlyFiles: [], runningProgram: null, ...more,
  }
}

const usage: Reading = {
  usage: { memoryUsed: 11.2 * GiB, memoryTotal: 16 * GiB, swapUsed: 2.4 * GiB, swapTotal: 8 * GiB, diskFree: 61 * GB, diskTotal: 512 * GB },
  health: { value: 85, level: 'healthy', problems: ['disk'] },
}

const work: Work = {
  repos: ['C:\\Users\\dina\\Code\\web-shop', 'C:\\Users\\dina\\Code\\travel-blog'],
  items: [
    task('web-shop', 'feat/one-page-checkout', 2, 'active', { kind: 'unmerged', ahead: 3 }, { uncommittedFiles: 2 }),
    task('travel-blog', 'feat/dark-mode', 26, 'active', { kind: 'unmerged', ahead: 1 }),
    task('web-shop', 'feat/search-filters', 74, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'fix/invoice-total', 146, 'done', { kind: 'merged', into: 'main' }),
    task('travel-blog', 'feat/photo-gallery', 190, 'done', { kind: 'merged', into: 'main' }),
    task('web-shop', 'feat/coupon-codes', 125, 'needsCheck', { kind: 'merged', into: 'main' }, { localOnlyFiles: ['.env'] }),
  ],
}

const local = 'C:\\Users\\dina\\AppData\\Local'
const clean: Cleanable = {
  worktrees: work.items.map((item, index) => ({ path: item.worktree.path, bytes: [2.1, 0.8, 1.4, 0.9, 0.6, 0.3][index]! * GB })),
  caches: [
    { id: 'gradle', name: 'Gradle', path: 'C:\\Users\\dina\\.gradle\\caches', bytes: 3.1 * GB },
    { id: 'npm', name: 'npm', path: `${local}\\npm-cache\\_cacache`, bytes: 1.8 * GB },
    { id: 'chrome', name: 'Google Chrome', path: `${local}\\Google\\Chrome\\User Data`, bytes: 0.7 * GB },
    { id: 'temp', name: 'Temp', path: `${local}\\Temp`, bytes: 0.4 * GB },
  ],
}

const open = (pid: number, name: string, memory: number, idleMinutes: number, more: Partial<OpenApp> = {}): OpenApp =>
  ({ pid, name, startedAt: 1, memory: memory * GiB, program: null, isInFront: false, wasUsed: true, idleSeconds: idleMinutes * 60, ...more })
const apps = [
  open(11, 'Google Chrome', 3.1, 0, { isInFront: true }), open(12, 'Visual Studio Code', 1.9, 4), open(13, 'Figma', 1.2, 96),
  open(14, 'Windows Terminal', 0.8, 12, { program: 'node' }), open(15, 'Slack', 0.62, 41), open(16, 'Spotify', 0.38, 185, { wasUsed: false }), open(17, 'Microsoft Word', 0.29, 8),
]

const program = (name: string, appBytes: number, leftoverBytes: number, days: number, evidence: InstalledApp['evidence'], blocker: InstalledApp['blocker'] = null): InstalledApp => ({
  id: `pc64:${name}`, name, publisher: null, lastSign: evidence && Date.now() / 1000 - days * day, evidence, leftovers: leftoverBytes ? [`C:\\Users\\dina\\AppData\\Roaming\\${name}`] : [],
  appBytes: appBytes * GB, leftoverBytes: leftoverBytes * GB, blocker, isRare: days > 90 && !!evidence && blocker !== 'running',
})
const installed = [
  program('Android Studio', 3.4, 1.1, 212, 'opened'), program('Blender', 1.3, 0.2, 154, 'opened'), program('OBS Studio', 0.5, 0.1, 131, 'dataChanged'), program('Google Chrome', 0.8, 0, 0, 'opened', 'running'),
  program('Visual Studio Code', 0.5, 0.6, 1, 'opened'), program('VLC media player', 0.2, 0, 20, 'installed'), program('Printer tools', 0.09, 0, 0, null, 'noUninstaller'), program('Small tool', 0, 0, 40, 'installed'),
]

/** Deletes nothing: it only answers what the core would say. */
const run = ({ chosen: { worktrees, tasks, caches, close, uninstall } }: { chosen: { worktrees: string[]; tasks: string[]; caches: string[]; close: { pid: number }[]; uninstall: string[] } }): Ran[] => [
  ...installed.filter((app) => uninstall.includes(app.id)).map((app): Ran => ({ id: `uninstall:${app.id}`, outcome: app.name === 'Blender'
    ? { kind: 'skipped', reason: 'notRemoved' } : { kind: 'done', freed: app.appBytes, note: app.leftovers.length ? { kind: 'leftoversMoved', count: 1 } : null } })),
  ...apps.filter((app) => close.some(({ pid }) => pid === app.pid)).map((app): Ran => app.name === 'Microsoft Word'
    ? { id: `app:${app.pid}`, outcome: { kind: 'skipped', reason: 'stillOpen' } }
    : { id: `app:${app.pid}`, outcome: { kind: 'done', freed: app.memory, note: null } }),
  ...clean.worktrees.filter((item) => worktrees.includes(item.path)).map((item, index): Ran => index === 1
    ? { id: item.path, outcome: { kind: 'skipped', reason: 'filesOpen' } }
    : { id: item.path, outcome: { kind: 'done', freed: item.bytes, note: null } }),
  ...clean.worktrees.filter((item) => tasks.includes(item.path)).map((item): Ran => ({ id: `task:${item.path}`, outcome: { kind: 'done', freed: item.bytes, note: { kind: 'branchKept' } } })),
  ...clean.caches.filter((item) => caches.includes(item.id)).map((item): Ran => ({ id: item.id, outcome: { kind: 'done', freed: item.bytes, note: null } })),
]

const shop = 'C:\\Users\\dina\\Code\\web-shop'
const blog = 'C:\\Users\\dina\\Code\\travel-blog'
const hash = (index: number) => index.toString(16).padStart(2, '0').repeat(20)

const branch = (name: string): GitRef => ({ name, kind: 'branch' })
const remote = (name: string): GitRef => ({ name, kind: 'remote' })
const tag = (name: string): GitRef => ({ name, kind: 'tag' })

function commit(index: number, subject: string, parents: number[], refs: GitRef[], days: number, author = 'Dina Putri'): GitCommit {
  return { hash: hash(index), parents: parents.map(hash), author, date: Date.now() / 1000 - days * day, subject, refs }
}

/** The same shape the core's lane reader gives for one merge between a branch and main. */
const shopRows: GraphRow[] = [
  { lane: 0, incoming: [], passing: [], outgoing: [0, 1] },
  { lane: 0, incoming: [0], passing: [1], outgoing: [0] },
  { lane: 1, incoming: [1], passing: [0], outgoing: [0] },
  { lane: 0, incoming: [0], passing: [], outgoing: [0] },
]
const oneLane: GraphRow = { lane: 0, incoming: [0], passing: [], outgoing: [0] }

const shopCommits: GitCommit[] = [
  commit(1, "Merge branch 'feat/coupon-codes'", [2, 3], [branch('main'), remote('origin/main')], 0.1),
  commit(2, 'Show the discount in the basket', [4], [], 0.4, 'Budi Santoso'),
  commit(3, 'Validate a coupon at checkout', [4], [branch('feat/coupon-codes')], 0.3, 'Budi Santoso'),
  commit(4, 'Keep the cart between visits', [5], [], 1.2),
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
]

const blogCommits: GitCommit[] = [
  commit(1, 'Add tags to posts', [2], [branch('main')], 0.6),
  commit(2, 'Write about Yogyakarta', [3], [], 2.2),
  commit(3, 'Make the photo grid bigger', [4], [], 5.4),
  commit(4, 'Fix the date on the archive page', [5], [], 9.7),
  commit(5, 'Set up the build', [6], [], 16.3),
  commit(6, 'Add the first post', [7], [], 30.8),
  commit(7, 'Start the blog', [], [], 44.0),
]

/** Rows for a straight run of commits, with nothing drawn below the oldest one. */
const straight = (count: number): GraphRow[] =>
  Array.from({ length: count }, (_, index) => (index === count - 1 ? { ...oneLane, outgoing: [] } : oneLane))

const histories: Record<string, { commits: GitCommit[]; rows: GraphRow[] }> = {
  [shop]: { commits: shopCommits, rows: [...shopRows, ...straight(shopCommits.length - shopRows.length)] },
  [blog]: { commits: blogCommits, rows: straight(blogCommits.length) },
}

/** Path, added and removed lines for each commit, in the same order as the history. */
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
]
const blogChanges: Change[][] = [
  [['src/tags.ts', 21, 0], ['src/Post.svelte', 9, 2]],
  [['content/yogyakarta.md', 64, 0]],
  [['src/Gallery.svelte', 18, 11]],
  [['src/Archive.svelte', 4, 4]],
  [['vite.config.ts', 15, 0], ['package.json', 21, 0]],
  [['content/hello.md', 38, 0]],
  [['README.md', 6, 0]],
]
const changes: Record<string, Change[][]> = { [shop]: shopChanges, [blog]: blogChanges }

const bodies: Record<string, string> = {
  [hash(1)]: 'The coupon branch was tested by Budi.\nIt works with the one-page checkout.',
  [hash(6)]: 'Sent through the mail queue, so the checkout does not wait for the server.',
}

const copies: Record<string, GitCopy> = {
  [shop]: {
    branch: 'main', head: hash(1), ahead: 2, behind: 0, remote: 'origin', isPublished: true, author: 'Dina Putri <dina@example.com>',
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
}

const branchLists: Record<string, GitBranch[]> = {
  [shop]: [
    { name: 'main', remote: null, folder: shop, date: Date.now() / 1000 - day * 0.1 },
    { name: 'feat/coupon-codes', remote: null, folder: `${shop}-coupon-codes`, date: Date.now() / 1000 - day * 0.3 },
    { name: 'feat/one-page-checkout', remote: null, folder: `${shop}-one-page-checkout`, date: Date.now() / 1000 - day * 0.1 },
    { name: 'share', remote: 'origin', folder: null, date: Date.now() / 1000 - day * 6 },
  ],
  [blog]: [
    { name: 'main', remote: null, folder: blog, date: Date.now() / 1000 - day * 0.6 },
    { name: 'feat/dark-mode', remote: null, folder: `${blog}-dark-mode`, date: Date.now() / 1000 - day * 1.1 },
  ],
}

/** Answers what the core would say, and refuses what it would refuse. */
function found(repo: string, hash: string) {
  const index = histories[repo]?.commits.findIndex((commit) => commit.hash === hash) ?? -1
  const commit = histories[repo]?.commits[index]
  if (!commit) throw new Error('that is not a commit of this project')
  return { commit, index }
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

const gitHistory = ({ repo, limit = 300 }: { repo: string; limit?: number }): GitHistory => {
  const history = histories[repo]
  if (!history) throw new Error('git cannot read this project')
  const end = Math.min(limit, history.commits.length)
  return { commits: history.commits.slice(0, end), rows: history.rows.slice(0, end), hasMore: history.commits.length > end }
}

const gitCommit = ({ repo, hash: wanted }: { repo: string; hash: string }): CommitDetails => {
  const { commit, index } = found(repo, wanted)
  return {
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

export const answers: Record<string, unknown> = {
  read_usage: usage, scan_work: work, scan_clean: clean, run_plan: run,
  read_disk_map: map, read_disk_contents: diskContents,
  git_history: gitHistory, git_commit: gitCommit, git_commit_diff: gitCommitDiff,
  git_commit_files: gitDone((copy, { files }) => { copy.files = copy.files.filter((file) => !files.includes(file.path)); copy.ahead++ }),
  git_push: gitDone((copy) => { copy.ahead = 0; copy.isPublished = true }), git_update: gitDone((copy) => { copy.behind = 0 }),
  git_switch: gitDone((copy, { branch }) => { copy.branch = branch }), git_create_branch: gitDone((copy, { text }) => { copy.branch = text.trim().toLowerCase().replaceAll(' ', '-').replace(/[^a-z0-9/-]/g, '') }),
  git_open_request: null,
  open_apps: apps, open_startup_list: null, scan_installed: installed, open_app_settings: null, open_feedback: null, send_feedback: ({ note }: { note: { text: string } }) => (note.text.includes('offline') ? 'offline' : 'sent'),
  git_working_copy: gitWorkingCopy, git_file_diff: gitFileDiff, git_branches: ({ repo }: { repo: string }) => branchLists[repo] ?? [],
}
