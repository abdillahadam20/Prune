import { isLinux } from './system'
import { invoke, isTauri } from '@tauri-apps/api/core'

export interface Usage { memoryUsed: number; memoryTotal: number; swapUsed: number; swapTotal: number; diskFree: number; diskTotal: number }
export type Level = 'troubled' | 'untidy' | 'healthy'
export interface Reading {
  usage: Usage
  health: { value: number; level: Level; problems: ('disk' | 'swap' | 'memory')[] }
  /** Processor time since the PC started. Two readings together tell how busy it is. */
  cpu: { busy: number; total: number } | null
}

export type Category = 'active' | 'done' | 'needsCheck'
export type State =
  | { kind: 'main' | 'noCommits' | 'detached' | 'missing' }
  | { kind: 'merged'; into: string }
  | { kind: 'unmerged'; ahead: number | null }
export interface WorkItem {
  repo: string
  worktree: { path: string; head: string; branch: string | null; isMain: boolean; isLocked: boolean }
  state: State
  uncommittedFiles: number | null
  lastCommit: number | null
  localOnlyFiles: string[] | null
  runningProgram: string | null
  /** When its folder was made, in seconds since 1970. */
  createdAt: number | null
  /** Every uncommitted file was in the main branch exactly like this at some time. */
  hasOnlyMainFiles: boolean
  /** Only for `detached`: what else has its commits. Null means that they may exist only here. */
  holder: { kind: 'main' | 'branch'; name: string } | null
  /** Only for the project's own folder, while it is on another branch than the main one: where that branch stands. */
  ownBranch: State | null
  servers: RunningServer[]
  /** Only when the user turned on GitHub. */
  pullRequest: PullRequest | null
  category: Category
}
/** A program that waits for visitors on a port and works inside a project. `kind` is null when Prune does not know what it is. */
export interface RunningServer {
  pid: number; name: string; folder: string; ports: number[]; startedAt: number; memory: number
  kind: string | null
  starter: 'claude' | 'terminal' | null
}
export interface PullRequest {
  number: number; url: string; state: 'open' | 'draft' | 'merged' | 'closed'
  isApproved: boolean; changesRequested: boolean; hasFailedChecks: boolean
  head: string; base: string
  /** Merged, and into the main branch. */
  isInMain: boolean
}
/** One of the user's own pull requests, in any project. `date` is the merge for merged ones, or else the last change. */
export interface OwnPullRequest {
  number: number; title: string; project: string; url: string; date: number
  stage: 'needsYou' | 'ready' | 'waiting' | 'draft' | 'merged'
  trouble: 'conflict' | 'failedChecks' | 'changesRequested' | 'checksRunning' | null
}
export type PullProblem = { kind: 'notInstalled' | 'notSignedIn' } | { kind: 'unreadable'; names: string[] }
export interface Pulls {
  tasks: { path: string; pullRequest: PullRequest | null; category: Category }[]
  /** Null when no account could answer. The list on screen then stays. */
  own: OwnPullRequest[] | null
  problem: PullProblem | null
}
/** A folder without git that was worked in lately. Paths of files are relative to it. Dates are seconds since 1970. */
export interface FolderWork {
  path: string
  /** Files lying directly in a place such as the Desktop, instead of a folder of their own. */
  isLoose: boolean
  files: { path: string; changedAt: number }[]
  latest: { path: string; changedAt: number }
  bytes: number
}
/** What an ignored file most likely is. */
export type LocalKind = 'rebuilt' | 'settings' | 'key' | 'database' | 'tool' | 'unknown'
export interface WorkDetails {
  commits: { hash: string; date: number; subject: string }[]
  /** Null when git could not tell. */
  files: { path: string; kind: ChangedKind }[] | null
  /** Ignored by git and only in this folder. */
  localFiles: { path: string; kind: LocalKind }[]
  programs: string[]
  createdAt: number | null
}
/** A folder the user asked Prune to check. `repos` are the git projects inside, `folders` everything else. */
export interface ChosenFolder { path: string; /** False when it was moved, deleted, or sits on a disk that is not connected. */ isReachable: boolean; repos: string[]; folders: FolderWork[] }
/** A git app or editor on this PC that can open a folder. */
export interface Tool { id: string; name: string }
export interface Work { repos: string[]; items: WorkItem[]; folders: FolderWork[]; chosen: ChosenFolder[]; /** Folders to look through. */ places: string[]; /** At least one task is of a project on GitHub. */ hasGithub: boolean }

export type FolderKind = 'folder' | 'installer' | 'video' | 'picture' | 'document' | 'archive' | 'other'
/** Why entries are shown together. Each one is only in the first group that fits. */
export type FolderGroup = 'installer' | 'twin' | 'unpacked' | 'screenshot' | 'untouched' | 'rest'
/** One file or folder lying directly in a folder the user opened. */
export interface FolderEntry {
  path: string; kind: FolderKind; group: FolderGroup; bytes: number
  /** When it was made here or last changed, in seconds. */
  touchedAt: number
  /** Null for a file. */
  fileCount: number | null
  /** The one that stays, when this is a copy. */
  twin: string | null
  /** Why it cannot be ticked. */
  blocker: 'project' | 'system' | 'cloud' | 'unreadable' | null
}
export interface FolderContents { path: string; isReadable: boolean; entries: FolderEntry[] }

export interface Cleanable {
  worktrees: { path: string; bytes: number }[]
  caches: { id: string; name: string; isTool: boolean; startsTicked: boolean; path: string; bytes: number }[]
  /** Null when Docker is not running. */
  docker: DockerContents | null
}

export type DiskKind = 'tool' | 'data'
export interface DiskPart { name: string; bytes: number; isFolder: boolean; isReadable: boolean }
export interface DiskFolder { path: string; kind: DiskKind; parts: DiskPart[]; isReadable: boolean }
export interface DiskContents { parts: DiskPart[]; isReadable: boolean }

export type Reason = 'alreadyGone' | 'programsUnknown' | 'changedSinceScan' | 'inUseOrEmpty' | 'filesOpen' | 'gitRefused' | 'notPermitted'
  | 'alreadyClosed' | 'offLimits' | 'programRunning' | 'notResponding' | 'stillOpen' | 'stillRunning' | 'notRemoved' | 'notStarted' | 'twinGone' | 'dockerClosed' | 'dockerRefused'
export type Outcome =
  | { kind: 'done'; freed: number; note: { kind: 'branchKept' } | { kind: 'insideDocker' } | { kind: 'entriesKept' | 'leftoversMoved' | 'leftoversKept' | 'helpersRunning'; count: number } | null }
  | { kind: 'skipped' | 'failed'; reason: Reason }
export interface Ran { id: string; outcome: Outcome }

export interface OpenApp {
  pid: number; name: string; startedAt: number; memory: number; program: string | null
  isInFront: boolean
  /** False when it was not in front since Prune was opened. */
  wasUsed: boolean
  idleSeconds: number
}

export interface InstalledApp {
  id: string; name: string; publisher: string | null
  lastSign: number | null
  evidence: 'opened' | 'dataChanged' | 'installed' | null
  /** The day it was installed or last updated. */
  installedAt: number | null
  /** Folders for data that carry its name, and what each takes. */
  leftovers: string[]
  leftoverSizes: number[]
  /** Zero when neither Windows nor its installer tells. */
  appBytes: number
  leftoverBytes: number
  /** A program from its own folder is open. Prune closes it before the uninstaller starts. */
  isRunning: boolean
  blocker: 'noUninstaller' | 'appStore' | null
  isRare: boolean
}

/** A program that opens together with Windows. */
export interface StartupItem {
  id: string; name: string; maker: string | null
  command: string
  /** Null when its command names no file that can be told for sure. */
  file: string | null
  isMissing: boolean
  isForEveryone: boolean
  isOn: boolean
}

export interface Device { model: string | null; processor: string | null; threads: number; graphics: string[]; system: string | null }
/** What Windows does not tell stays null. */
export interface DiskState { path: string; kind: 'SSD' | 'HDD' | null; health: 'good' | 'warning' | 'bad' | null; celsius: number | null }

export type RefKind = 'branch' | 'remote' | 'tag'
export interface GitRef { name: string; kind: RefKind }
export interface GitCommit { hash: string; parents: string[]; author: string; date: number; subject: string; refs: GitRef[]; /** Only read when one branch is shown. */ fileCount: number | null }
/** Where one commit sits and the lines that join it to its neighbours. */
export interface GraphRow { lane: number; incoming: number[]; passing: number[]; outgoing: number[] }
export interface GitHistory {
  commits: GitCommit[]; rows: GraphRow[]; hasMore: boolean
  /** The commit of the main branch this one started from. */
  start: { commit: GitCommit; graph: GraphRow } | null
  /** Those that are only on this PC. */
  unpushed: string[]
}
export interface CommitFile { path: string; oldPath: string | null; added: number | null; removed: number | null }
export interface CommitDetails {
  hash: string; author: string; date: number; subject: string; body: string
  isMerge: boolean; files: CommitFile[]; page: string | null
  /** The branches it is on. Only the main one when that has it. */
  branches: string[]
}
export interface DiffLine { kind: 'added' | 'removed' | 'same' | 'gap'; text: string }
export type ChangedKind = 'added' | 'changed' | 'deleted'
export interface GitFile { path: string; kind: ChangedKind; mayHoldSecrets: boolean }
export interface GitCopy {
  branch: string | null; head: string; files: GitFile[]
  author: string | null; remote: string | null; isPublished: boolean; ahead: number; behind: number
  /** A merge or rebase was started and not finished. */
  isUnfinished: boolean; mainBranch: string | null; canRequest: boolean
}
export interface SignIn { service: 'gitHub' | 'gitLab' | 'other'; need: 'account' | 'trustServer'; host: string; usesSsh: boolean }
export type GitOutcome =
  | { kind: 'done' | 'changedMeanwhile' | 'serverIsAhead' | 'diverged' | 'wouldLoseCommits' | 'offline' | 'timedOut' }
  | { kind: 'notSignedIn'; signIn: SignIn }
  | { kind: 'failed'; words: string }
export interface GitBranch { name: string; remote: string | null; folder: string | null; date: number }
/** A branch held against the main one: `ahead` counts the commits main does not have. */
export interface BranchLine extends GitBranch { tip: string; ahead: number; isMain: boolean }

/** In a browser there is no core to ask, so the screens show made-up data. Never in the app itself. */
async function ask<T>(command: string, input?: Record<string, unknown>): Promise<T> {
  if (isTauri()) return invoke<T>(command, input)
  const { answers, asOnLinux, asOnWindows } = await import('./demo')
  const answer = answers[command]
  const found = await (typeof answer === 'function' ? answer(isLinux ? asOnWindows(input) : input) : answer)
  return (isLinux ? asOnLinux(found) : found) as T
}

export const readUsage = () => ask<Reading | null>('read_usage')
/** Looks in the user's own folder when `searchesHome`, and in the folders they chose. */
export const scanWork = (searchesHome: boolean, chosen: string[]) => ask<Work>('scan_work', { searchesHome, chosen })
/** Windows' own window for choosing folders. Empty when the user cancels. */
export const chooseFolders = (title: string, button: string) => ask<string[]>('choose_folders', { title, button })
export const tools = () => ask<Tool[]>('tools')
export const openWith = (path: string, tool: string) => ask<null>('open_with', { path, tool })
/** Reads one task of the last scan: its commits, changed files and open programs. */
export const workDetails = (path: string) => ask<WorkDetails>('work_details', { path })
/** Asks GitHub through its own tool, `gh`. Only when the user switched it on. */
export const loadPullRequests = () => ask<Pulls>('load_pull_requests')
/** The user switched it off: the tasks as they are without GitHub. */
export const forgetPullRequests = () => ask<Pulls>('forget_pull_requests')
/** Only a page the last answer named. */
export const openPullRequest = (url: string) => ask<null>('open_pull_request', { url })
/** Only the tasks and their servers again. */
export const checkTasks = (searchesHome: boolean, chosen: string[]) => ask<Pick<Work, 'repos' | 'items'>>('check_work', { searchesHome, chosen })
/** Only a port that the last scan found. */
export const openServer = (port: number) => ask<null>('open_server', { port })
/** `newestFile` shows the file in its folder and does not start it. Only for a `FolderWork`. */
export const openWorkIn = (path: string, target: 'folder' | 'terminal' | 'newestFile') => ask<null>('open_work', { path, with: target })
export const scanClean = () => ask<Cleanable>('scan_clean')
export interface CacheEntry { name: string; bytes: number }
/** What a cache would lose, the biggest first. */
export const readCache = (id: string) => ask<CacheEntry[]>('read_cache', { id })
export const showCache = (id: string) => ask<null>('show_cache', { id })
/** `bytes` is null when Docker does not know. `canGo` belongs to what Clean offers by itself; `thing` is set when the user may pick it. */
export interface DockerEntry { name: string; detail: string; bytes: number | null; isInUse: boolean; canGo: boolean; thing: DockerThing | null }
export interface DockerThing { kind: 'container' | 'volume' | 'image'; id: string; name: string; bytes: number | null }
export interface DockerContents { builds: DockerEntry[]; images: DockerEntry[]; containers: DockerEntry[]; volumes: DockerEntry[] }
/** Null when Docker is not running. */
export const readDocker = () => ask<DockerContents | null>('read_docker')
/** A disk with a letter. `path` is "D:\\"; `label` is empty when it has no name. */
export interface Drive { path: string; label: string; free: number; total: number; isSystem: boolean }
export const readDrives = () => ask<Drive[]>('read_drives')
/** Reads only. The map names its folders; only those may be opened afterwards. Null means the disk Windows is on. */
export const diskMap = (drive: string | null) => ask<DiskFolder[]>('read_disk_map', { drive })
export const diskContents = (path: string) => ask<DiskContents>('read_disk_contents', { path })
/** Null when Windows does not tell. */
export const openApps = () => ask<OpenApp[] | null>('open_apps')
export const scanStartup = () => ask<StartupItem[]>('scan_startup')
/** Shows the file or a page about it, and never starts it. `web` searches for its name and maker in the browser. */
export const openStartupItem = (id: string, about: 'folder' | 'properties' | 'web') => ask<null>('open_startup_item', { id, about })
export const readDevice = () => ask<Device>('read_device')
export const readDiskStates = () => ask<DiskState[]>('read_disk_states')
/** Windows' own page, where programs are switched off. */
export const openStartupList = () => ask<null>('open_startup_list')
export const scanInstalled = () => ask<InstalledApp[]>('scan_installed')
export type FeedbackKind = 'broken' | 'idea' | 'other'
export const sendFeedback = (note: { kind: FeedbackKind; text: string; email: string; stars: number | null }) => ask<'sent' | 'offline' | 'refused'>('send_feedback', { note })
export const openFeedback = (isIndonesian: boolean) => ask<null>('open_feedback', { isIndonesian })
export const openAppSettings = () => ask<null>('open_app_settings')
/** Reads only. A folder may be read when the last scan or a folder read before named it. */
export const readFolder = (path: string) => ask<FolderContents>('read_folder', { path })
/** In File Explorer, which never starts the file. `inside` opens the folder itself. */
export const showEntry = (path: string, inside: boolean) => ask<null>('show_entry', { path, inside })
/** Width and height in four bytes each, then the pixels. Empty without a picture. */
export const readThumbnail = (path: string, isLarge: boolean) => ask<ArrayBuffer>('read_thumbnail', { path, isLarge })
/** Deletes, closes apps and starts uninstallers. Only the plan calls this, after the question. */
export const runPlan = (worktrees: string[], tasks: string[], folders: string[], files: { path: string; bytes: number; touchedAt: number }[], isPermanent: boolean, caches: string[], close: { pid: number; startedAt: number }[], uninstall: { id: string; leftovers: string[] }[], docker: { kind: DockerThing['kind']; id: string }[]) =>
  ask<Ran[]>('run_plan', { chosen: { worktrees, tasks, folders, files, isPermanent, caches, close, uninstall, docker } })

/** Reads only. A project may be read only when the last scan found it. */
export const gitLines = (repo: string) => ask<BranchLine[]>('git_lines', { repo })
/** One branch, or everything without one. `isOwn` leaves out what the main branch has too. */
export const gitHistory = (repo: string, line: { tip: string; isOwn: boolean } | null, limit: number) => ask<GitHistory>('git_history', { repo, line, limit })
export const gitCommit = (repo: string, hash: string) => ask<CommitDetails>('git_commit', { repo, hash })
/** Its page on GitHub or GitLab, in the browser. */
export const gitOpenCommit = (repo: string, hash: string) => ask<null>('git_open_commit', { repo, hash })
/** Null when the change is bigger than the screen draws. */
export const gitCommitDiff = (repo: string, hash: string, file: string) => ask<DiffLine[] | null>('git_commit_diff', { repo, hash, file })
export const gitWorkingCopy = (repo: string) => ask<GitCopy>('git_working_copy', { repo })
export const gitFileDiff = (repo: string, path: string) => ask<DiffLine[] | null>('git_file_diff', { repo, path })
export const gitBranches = (repo: string) => ask<GitBranch[]>('git_branches', { repo })

/** What the screen showed when the button was pressed. The core does nothing when the project moved on since. */
const seen = ({ branch, head, remote }: GitCopy) => ({ branch, head, remote })
export const gitCommitFiles = (folder: string, copy: GitCopy, files: string[], summary: string, body: string) =>
  ask<GitOutcome>('git_commit_files', { folder, seen: seen(copy), files, summary, body })
/** Only after the question that names the server and the branch. */
export const gitPush = (folder: string, copy: GitCopy) => ask<GitOutcome>('git_push', { folder, seen: seen(copy) })
export const gitUpdate = (folder: string, copy: GitCopy) => ask<GitOutcome>('git_update', { folder, seen: seen(copy) })
export const gitSwitch = (folder: string, copy: GitCopy, branch: string) => ask<GitOutcome>('git_switch', { folder, seen: seen(copy), branch })
export const gitCreateBranch = (folder: string, copy: GitCopy, text: string) => ask<GitOutcome>('git_create_branch', { folder, seen: seen(copy), text })
export const gitOpenRequest = (folder: string) => ask<null>('git_open_request', { folder })

export type UpdateProblem = 'offline' | 'noAnswer' | 'damaged' | 'notPermitted'
export const appVersion = () => ask<string>('app_version')
/** The newer version, or null when this is the newest. Fails with an `UpdateProblem`. */
export const checkUpdate = () => ask<string | null>('check_update')
/** Only after the question whether to update. */
export const downloadUpdate = () => ask<null>('download_update')
/** Starts the downloaded installer, which closes this Prune. */
export const startUpdate = () => ask<null>('start_update')
export const openReleasePage = () => ask<null>('open_release_page')
export const openSupport = (page: 'github' | 'saweria') => ask<null>('open_support', { page })

export const ICON_SIDE = 64
/** Pixels of the app's own icon: red, green, blue, how solid. Empty when it has none. */
export type WithIcon = InstalledApp | OpenApp | StartupItem
export const readIcon = (app: WithIcon) => ('pid' in app
  ? ask<ArrayBuffer>('open_app_icon', { run: { pid: app.pid, startedAt: app.startedAt } }) : ask<ArrayBuffer>('command' in app ? 'startup_icon' : 'installed_icon', { id: app.id }))
