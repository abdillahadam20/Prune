import { tr } from './language'

/** What changed for the user in each version, newest first. The website says the same. */
export const news = () => [
  { version: '0.3.1', lines: [tr('Small fixes for the Mac. Nothing changes on Windows.', 'Perbaikan kecil untuk Mac. Di Windows tidak ada yang berubah.')] },
  { version: '0.3.0', lines: [
    tr('Dark mode. You find it in the settings; light stays the standard.', 'Mode gelap. Pilihannya ada di pengaturan, dan bawaannya tetap terang.'),
    tr('Every disk of your PC shows up, with how much is free.', 'Semua disk di PC kamu tampil, lengkap dengan sisa ruangnya.'),
    tr('A summary of your PC on Home: model, processor, memory and the state of its disks.', 'Ringkasan PC kamu di Beranda: model, prosesor, memori, dan kondisi disknya.'),
    tr('The programs that open together with Windows are listed in Prune.', 'Program yang ikut menyala bersama Windows bisa dilihat langsung di Prune.'),
    tr('Sort apps by size, name or the day they were installed.', 'App bisa diurutkan menurut ukuran, nama, atau tanggal pasang.'),
    tr('Choose which leftover files of an app go when you uninstall it.', 'Pilih sendiri sisa file mana yang ikut dibuang saat uninstall.'),
    tr('Fixed: memory did not go down when an app left parts of itself running.', 'Perbaikan: memori tidak turun kalau sebuah app masih menyisakan proses yang berjalan.'),
    tr('Fixed: sizes did not match File Explorer.', 'Perbaikan: ukuran file tidak sama dengan yang tertulis di File Explorer.'),
  ] },
  { version: '0.2.0', lines: [tr('The first version for Windows.', 'Versi pertama untuk Windows.')] },
]
