import { tr } from './language'
import { isLinux } from './system'

/** What changed for the user in each version, newest first. The website says the same. */
const all = () => [
  { version: '0.10.0', lines: [
    tr('Work shows where each task is on your disk.', 'Pekerjaan menampilkan lokasi folder tiap pekerjaan di disk.'),
    tr('Copies without a branch of their own are recognised. Prune says which branch has the same commits, or warns that they would be lost.', 'Salinan tanpa branch sendiri sekarang dikenali. Prune menyebut branch mana yang punya commit yang sama, atau memperingatkan kalau commit-nya bisa hilang.'),
    tr('New in Work: projects that are still on a branch that was already merged. Click one to change branch in Git.', 'Baru di Pekerjaan: proyek yang masih berada di branch yang sudah digabung. Klik satu untuk pindah branch di Git.'),
  ] },
  { version: '0.9.0', lines: isLinux ? [
    tr('The first version for Linux. Prune shows what fills your PC, cleans caches and finished work, and lists what your apps use.', 'Versi pertama untuk Linux. Prune menunjukkan apa yang memenuhi PC kamu, membersihkan cache dan pekerjaan yang selesai, dan menampilkan app mana yang paling banyak memakai memori dan ruang.'),
  ] : [
    tr('Safer: a project from someone else can no longer make Prune write over files when it is read.', 'Lebih aman: proyek dari orang lain tidak bisa lagi membuat Prune menimpa file saat dibaca.'),
    tr('Faster: many tasks of one project, and the sizes of apps and caches, are read several at a time.', 'Lebih cepat: pekerjaan yang banyak di satu proyek, serta ukuran app dan cache, dibaca beberapa sekaligus.'),
    tr('Prune does less while you work in another app.', 'Prune lebih santai saat kamu memakai app lain.'),
  ] },
  { version: '0.8.0', lines: [
    tr('Work shows the folder of each task next to its project, so you can find the one you see in File Explorer.', 'Pekerjaan menampilkan nama folder tiap pekerjaan di samping proyeknya, jadi gampang dicocokkan dengan yang kamu lihat di File Explorer.'),
    tr('Files that exist only in one task now say what they are: build files, settings that may hold passwords, a database, or something Prune does not know.', 'File yang cuma ada di satu pekerjaan sekarang ada keterangannya: hasil build, pengaturan yang bisa berisi password, database, atau file yang tidak dikenal Prune.'),
    tr('Fireworks while Prune scans, until 5 January. They follow Holiday decorations in the settings.', 'Kembang api saat Prune memindai, sampai 5 Januari. Ikut pilihan Hiasan musiman di pengaturan.'),
  ] },
  { version: '0.7.0', lines: [
    tr('Work lists the dev servers that still run in your projects, with their port and who started them. Open one from there, or see how to stop it.', 'Pekerjaan menampilkan dev server yang masih jalan di proyekmu, lengkap dengan port dan siapa yang menyalakannya. Bisa dibuka dari situ, dan ada cara menghentikannya.'),
    tr('Choose which Docker volumes, containers and images to delete, one by one. Nothing is ticked for you.', 'Pilih volume, container, dan image Docker mana yang dihapus, satu per satu. Tidak ada yang dicentang otomatis.'),
    tr('See your tasks by folder, and check them again in seconds with the round arrow.', 'Lihat pekerjaan per folder, dan cek ulang dalam hitungan detik dengan panah melingkar.'),
    tr('Clearer tasks: uncommitted files are always counted, and Prune says when a task was left empty or is already in the main version.', 'Status pekerjaan lebih jelas: file yang belum di-commit selalu dihitung, dan Prune memberi tahu kalau pekerjaan dibiarkan kosong atau sudah ada di versi utama.'),
  ] },
  { version: '0.6.0', lines: [
    tr('Clean shows what Docker no longer needs: its build cache, and old images without a name. Volumes and containers are never touched.', 'Bersihkan menampilkan yang tidak lagi dibutuhkan Docker: cache build-nya dan image lama tanpa nama. Volume dan container tidak pernah disentuh.'),
    tr('See what is inside each row on Clean, and click a name in the plan to go to where it is.', 'Lihat isi tiap baris di Bersihkan, dan klik nama di rencana untuk membuka tempatnya.'),
    tr('After a clean-up, the Clean button comes back by itself when you tick something or go to another screen.', 'Setelah bersih-bersih, tombol Bersihkan muncul lagi sendiri begitu kamu mencentang sesuatu atau pindah layar.'),
  ] },
  { version: '0.5.0', lines: [
    tr('A softer glass look, with clearer edges around the cards.', 'Tampilan kaca yang lebih lembut, dengan pinggir kartu yang lebih jelas.'),
    tr('Prune asks when a new version is out. Choose Later, and it asks again after a week.', 'Prune bertanya kalau ada versi baru. Pilih Nanti, dan Prune bertanya lagi seminggu kemudian.'),
  ] },
  { version: '0.4.1', lines: [tr('The Christmas snow keeps falling while you use Prune.', 'Salju Natal terus turun selama kamu memakai Prune.')] },
  { version: '0.4.0', lines: [
    tr('Look through Downloads or any other folder. Prune sorts what is in it: installers, copies of the same file, old screenshots and more.', 'Rapikan Downloads atau folder mana pun. Isinya dikelompokkan: installer, file kembar, tangkapan layar lama, dan lainnya.'),
    tr('See files as pictures in a grid or as a list, and look at one large before you decide.', 'File bisa dilihat sebagai grid bergambar atau daftar, dan ditampilkan besar dulu sebelum kamu memutuskan.'),
    tr('A short tour for new users. You find it in the settings.', 'Tur singkat untuk yang baru memakai Prune. Bisa dibuka lagi dari pengaturan.'),
    tr('A glass look, if you want it. Prune asks once, and the switch is in the settings.', 'Tampilan kaca, kalau kamu mau. Prune bertanya sekali, dan sakelarnya ada di pengaturan.'),
    tr('Lights, snow and a hat around Christmas and New Year. You can turn them off.', 'Lampu, salju, dan topi di sekitar Natal dan Tahun Baru. Bisa dimatikan.'),
    tr('Safer: Prune reads git projects without starting programs that their settings name.', 'Lebih aman: Prune membaca proyek git tanpa menjalankan program yang disebut di pengaturan proyeknya.'),
  ] },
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

/** Prune for Linux began with 0.9.0, and has nothing to tell about versions it did not have. */
export const news = () => isLinux ? all().slice(0, all().findIndex((notes) => notes.version === '0.9.0') + 1) : all()
