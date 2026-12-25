import { markRaw, reactive, shallowReactive } from 'vue'
import { readFolder, type FolderContents, type FolderEntry, type FolderGroup, type FolderKind } from './api'

export type Order = 'groups' | 'biggest' | 'oldest' | 'name'
export type Look = 'grid' | 'list'

/** Upper and lower case, both slashes, and one at the end mean the same path on Windows. */
export const keyOf = (path: string) => path.replaceAll('/', '\\').replace(/\\+$/, '').toLowerCase()
export const parentOf = (path: string) => path.replace(/[\\/]+[^\\/]+[\\/]*$/, '')

/** Looking through folders on the Work screen: which one is open, what it holds, and what the user ticked in it. */
export const browser = reactive({
  /** What was found in each folder that was read so far, by its key. */
  found: shallowReactive(new Map<string, FolderContents>()),
  reading: new Set<string>(),
  /** The folder whose page is open, after the ones it was opened from. */
  path: [] as string[],
  kind: 'all' as FolderKind | 'all',
  /** Set while one group is open. */
  group: null as FolderGroup | null,
  order: 'groups' as Order,
  query: '',
  /** Shown large next to the list. */
  shown: null as FolderEntry | null,
  look: (localStorage.getItem('folderLook') === 'list' ? 'list' : 'grid') as Look,
  /** By key. Nothing gets in here on its own. */
  ticked: shallowReactive(new Map<string, FolderEntry>()),
})

export const contentsOf = (folder: string) => browser.found.get(keyOf(folder))

function startOver() { Object.assign(browser, { kind: 'all', group: null, query: '', shown: null }) }

export function openFolder(folder: string) {
  const known = browser.path.findIndex((path) => keyOf(path) === keyOf(folder))
  if (known >= 0) browser.path.splice(known + 1)
  else browser.path.push(folder)
  startOver()
  void readContents(folder)
}
export function goBack() {
  if (browser.group) { browser.group = null; return }
  browser.path.pop()
  startOver()
}
export function closeFolders() {
  browser.path = []
  startOver()
}
export function setKind(kind: FolderKind | 'all') { browser.kind = kind; browser.group = null }
export function setOrder(order: Order) { browser.order = order; browser.group = null }
export function setLook(look: Look) { browser.look = look; localStorage.setItem('folderLook', look) }

export async function readContents(folder: string) {
  const key = keyOf(folder)
  if (browser.reading.has(key)) return
  browser.reading.add(key)
  take(await readFolder(folder).catch((): FolderContents => ({ path: folder, isReadable: false, entries: [] })))
  browser.reading.delete(key)
}
export const readMissing = (folders: string[]) => Promise.all(folders.filter((folder) => !contentsOf(folder)).map(readContents))
/** Everything that was read before, because files came or went. */
export const readAgain = () => Promise.all([...browser.found.values()].map(({ path }) => readContents(path)))

function take(contents: FolderContents) {
  const folder = keyOf(contents.path)
  browser.found.set(folder, markRaw(contents))
  // A tick is for the file as it was when the user looked at it.
  const now = new Map(contents.entries.map((entry) => [keyOf(entry.path), entry]))
  for (const [key, entry] of [...browser.ticked]) {
    if (keyOf(parentOf(entry.path)) !== folder) continue
    const same = now.get(key)
    if (same && same.bytes === entry.bytes && same.touchedAt === entry.touchedAt && !same.blocker) browser.ticked.set(key, same)
    else browser.ticked.delete(key)
  }
  if (browser.shown && keyOf(parentOf(browser.shown.path)) === folder) browser.shown = now.get(keyOf(browser.shown.path)) ?? null
}

export const isTicked = (entry: FolderEntry) => browser.ticked.has(keyOf(entry.path))
export function setTicked(entries: FolderEntry[], isOn: boolean) {
  for (const entry of entries) {
    if (entry.blocker) continue
    if (isOn) browser.ticked.set(keyOf(entry.path), entry)
    else browser.ticked.delete(keyOf(entry.path))
  }
}

/** Gone from the disk, so also from the lists until they are read again. */
export function takeOff(paths: string[]) {
  const gone = new Set(paths.map(keyOf))
  for (const key of gone) browser.ticked.delete(key)
  if (browser.shown && gone.has(keyOf(browser.shown.path))) browser.shown = null
  for (const [key, contents] of browser.found) {
    if (contents.entries.some((entry) => gone.has(keyOf(entry.path)))) browser.found.set(key, markRaw({ ...contents, entries: contents.entries.filter((entry) => !gone.has(keyOf(entry.path))) }))
  }
}
