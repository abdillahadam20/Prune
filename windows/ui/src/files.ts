import { AppWindow, Archive, File, FileText, Film, Folder, Image } from 'lucide-vue-next'
import type { Component } from 'vue'
import type { FolderEntry, FolderGroup, FolderKind } from './api'
import type { Tint } from './colors'
import { ago, counted, tr } from './language'
import { folderName } from './wording'

export const kinds: Record<FolderKind, { title: () => string; icon: Component; tint: Tint }> = {
  folder: { title: () => tr('Folders', 'Folder'), icon: Folder, tint: 'blue' },
  installer: { title: () => tr('Installers', 'Installer'), icon: AppWindow, tint: 'amber' },
  video: { title: () => tr('Videos', 'Video'), icon: Film, tint: 'violet' },
  picture: { title: () => tr('Pictures', 'Gambar'), icon: Image, tint: 'green' },
  document: { title: () => tr('Documents', 'Dokumen'), icon: FileText, tint: 'teal' },
  archive: { title: () => tr('Archives', 'Arsip'), icon: Archive, tint: 'brown' },
  other: { title: () => tr('Other', 'Lainnya'), icon: File, tint: 'dim' },
}

export const fileGroups: Record<FolderGroup, { title: () => string; reason: () => string; tint: Tint }> = {
  installer: { title: () => tr('Installers', 'Installer'), reason: () => tr('Usually not needed once the app is installed.', 'Biasanya tidak dibutuhkan lagi setelah app-nya terpasang.'), tint: 'amber' },
  twin: { title: () => tr('Same file twice', 'File kembar'), reason: () => tr('Exactly the same as another file here. One stays.', 'Isinya sama persis dengan file lain di sini. Satu tetap disimpan.'), tint: 'teal' },
  unpacked: { title: () => tr('Archives already opened', 'Arsip yang sudah dibuka'), reason: () => tr('A folder of the same name is next to it.', 'Folder dengan nama yang sama ada di sebelahnya.'), tint: 'brown' },
  screenshot: { title: () => tr('Old screenshots', 'Tangkapan layar lama'), reason: () => tr('Older than 30 days.', 'Umurnya lebih dari 30 hari.'), tint: 'green' },
  untouched: { title: () => tr('Not changed for long', 'Lama tidak diubah'), reason: () => tr('Not changed for over 6 months.', 'Lebih dari 6 bulan tidak diubah.'), tint: 'violet' },
  rest: { title: () => tr('Everything else', 'Sisanya'), reason: () => tr('Changed lately, or nothing says it may go. Look for yourself.', 'Baru diubah, atau tidak ada tanda boleh dihapus. Lihat sendiri dulu.'), tint: 'dim' },
}

export const bytesOf = (entries: Iterable<FolderEntry>) => [...entries].reduce((sum, entry) => sum + entry.bytes, 0)

/** How much each kind takes, in a fixed order, so that a colour is always at the same place. */
export const byKind = (entries: FolderEntry[]) => (Object.keys(kinds) as FolderKind[]).map((kind) => {
  const own = entries.filter((entry) => entry.kind === kind)
  return { kind, count: own.length, bytes: bytesOf(own) }
}).filter(({ count }) => count)

export const lastChanged = (entry: FolderEntry) => tr('changed ', 'diubah ') + ago(entry.touchedAt)

/** What it is, in a few words. */
export function about(entry: FolderEntry) {
  const name = folderName(entry.path)
  const ending = name.includes('.') ? name.split('.').pop()!.toUpperCase() : ''
  const text = entry.fileCount === null ? ending || 'File' : counted(entry.fileCount, 'file', 'file') + tr(' inside', ' di dalamnya')
  return entry.twin ? text + tr(', same as ', ', sama dengan ') + folderName(entry.twin) : text
}

const blockers: Record<NonNullable<FolderEntry['blocker']>, () => string> = {
  project: () => tr('Part of a git project. Prune only deletes those as a whole task.', 'Bagian dari proyek git. Prune hanya menghapusnya sebagai satu pekerjaan utuh.'),
  system: () => tr('Belongs to Windows, so it stays.', 'Bawaan Windows, jadi tidak bisa dihapus dari sini.'),
  cloud: () => tr('Only in the cloud, such as OneDrive. It takes no space here, and deleting it would remove it from your other devices too.', 'Hanya ada di cloud, misalnya OneDrive. Tidak memakan ruang di sini, dan kalau dihapus ikut hilang di perangkatmu yang lain.'),
  unreadable: () => tr('Prune cannot read all of it, so it stays.', 'Tidak semua isinya bisa dibaca, jadi tidak bisa dihapus dari sini.'),
}
export const whyNot = (entry: FolderEntry) => (entry.blocker ? blockers[entry.blocker]() : null)
