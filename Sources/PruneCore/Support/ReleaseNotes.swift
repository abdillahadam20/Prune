/// What changed in a version, in the words of someone who uses Prune.
public struct ReleaseNotes: Equatable, Sendable, Identifiable {
    public let version: String
    public let lines: [String]
    public var id: String { version }

    /// The newest version first. A new version gets its lines at the top, before it is released.
    public static var all: [ReleaseNotes] {
        [
            ReleaseNotes(version: "0.10.0", lines: [
                tr("Uninstall also finds files that an app keeps in folders such as .config and .local. What Prune knows only by its name is not ticked, so you decide.",
                   "Uninstall juga menemukan file yang disimpan app di folder seperti .config dan .local. Yang dikenali dari namanya saja tidak dicentang, jadi kamu yang memutuskan."),
                tr("Work shows where each task is on your disk.",
                   "Pekerjaan menampilkan lokasi folder tiap pekerjaan di disk."),
                tr("Copies without a branch of their own are recognised. Prune says which branch has the same commits, or warns that they would be lost.",
                   "Salinan tanpa branch sendiri sekarang dikenali. Prune menyebut branch mana yang punya commit yang sama, atau memperingatkan kalau commit-nya bisa hilang."),
                tr("New in Work: projects that are still on a branch that was already merged. Click one to change branch in Git.",
                   "Baru di Pekerjaan: proyek yang masih berada di branch yang sudah digabung. Klik satu untuk pindah branch di Git."),
            ]),
            ReleaseNotes(version: "0.9.0", lines: [
                tr("Safer: a project from someone else can no longer start commands or write over files when Prune reads it.",
                   "Lebih aman: proyek dari orang lain tidak bisa lagi menjalankan perintah atau menimpa file saat dibaca Prune."),
                tr("Faster: a project with many tasks is read about three times as fast.",
                   "Lebih cepat: proyek dengan banyak pekerjaan dibaca sekitar tiga kali lebih cepat."),
                tr("The Git screen does less while you work in another app.",
                   "Layar Git lebih santai saat kamu memakai app lain."),
            ]),
            ReleaseNotes(version: "0.8.0", lines: [
                tr("Work shows the folder of each task next to its project, so you can find the one you see in Finder.",
                   "Pekerjaan menampilkan nama folder tiap pekerjaan di samping proyeknya, jadi gampang dicocokkan dengan yang kamu lihat di Finder."),
                tr("Files that exist only in one task now say what they are: build files, settings that may hold passwords, a database, or something Prune does not know.",
                   "File yang cuma ada di satu pekerjaan sekarang ada keterangannya: hasil build, pengaturan yang bisa berisi password, database, atau file yang tidak dikenal Prune."),
                tr("Fireworks while Prune scans, until 5 January. They follow Holiday decorations in the settings.",
                   "Kembang api saat Prune memindai, sampai 5 Januari. Ikut pilihan Hiasan musiman di pengaturan."),
                tr("Fixed: the word Memory broke in two at the top of a smaller window.",
                   "Perbaikan: tulisan Memori terpotong di bagian atas jendela yang lebih kecil."),
            ]),
            ReleaseNotes(version: "0.7.0", lines: [
                tr("Work lists the dev servers that still run in your projects, with their port and who started them. You can open or stop them.",
                   "Pekerjaan menampilkan dev server yang masih jalan di proyekmu, lengkap dengan port dan siapa yang menyalakannya. Bisa dibuka atau dihentikan."),
                tr("Choose which Docker volumes, containers and images to delete, one by one. Nothing is ticked for you.",
                   "Pilih volume, container, dan image Docker mana yang dihapus, satu per satu. Tidak ada yang dicentang otomatis."),
                tr("See your tasks by folder, and check them again in seconds with the round arrow.",
                   "Lihat pekerjaan per folder, dan cek ulang dalam hitungan detik dengan panah melingkar."),
                tr("Clearer tasks: uncommitted files are always counted, and Prune says when a task was left empty or is already in the main version.",
                   "Status pekerjaan lebih jelas: file yang belum di-commit selalu dihitung, dan Prune memberi tahu kalau pekerjaan dibiarkan kosong atau sudah ada di versi utama."),
            ]),
            ReleaseNotes(version: "0.6.0", lines: [
                tr("Clean shows what Docker no longer needs: its build cache, and old images without a name. Volumes and containers are never touched.",
                   "Bersihkan menampilkan yang tidak lagi dibutuhkan Docker: cache build-nya dan image lama tanpa nama. Volume dan container tidak pernah disentuh."),
                tr("See what is inside each row on Clean, and click a name in the plan to go to where it is.",
                   "Lihat isi tiap baris di Bersihkan, dan klik nama di rencana untuk membuka tempatnya."),
                tr("After a clean-up, the Clean button comes back by itself when you tick something or go to another screen.",
                   "Setelah bersih-bersih, tombol Bersihkan muncul lagi sendiri begitu kamu mencentang sesuatu atau pindah layar."),
            ]),
            ReleaseNotes(version: "0.5.0", lines: [
                tr("A new glass look: only the cards are glass, over soft colours. Your wallpaper no longer changes how well you can read.",
                   "Tampilan kaca yang baru: hanya kartunya yang kaca, di atas warna lembut. Wallpaper tidak lagi memengaruhi tulisannya."),
                tr("Small fixes install themselves while you are not using Prune. You can turn that off in the settings.",
                   "Perbaikan kecil terpasang sendiri saat Prune tidak kamu pakai. Bisa dimatikan di pengaturan."),
                tr("Prune asks when a bigger version is out. Choose Later, and it asks again after a week.",
                   "Prune bertanya kalau ada versi yang lebih besar. Pilih Nanti, dan Prune bertanya lagi seminggu kemudian."),
            ]),
            ReleaseNotes(version: "0.4.1", lines: [
                tr("Fixed: the glass look only showed after opening Prune again. It now changes right away.",
                   "Perbaikan: tampilan kaca baru terlihat setelah Prune dibuka ulang. Sekarang langsung berubah."),
                tr("The Christmas snow keeps falling while you use Prune.",
                   "Salju Natal terus turun selama kamu memakai Prune."),
            ]),
            ReleaseNotes(version: "0.4.0", lines: [
                tr("Look through Downloads or any other folder. Prune sorts what is in it: installers, copies of the same file, old screenshots and more.",
                   "Rapikan Downloads atau folder mana pun. Isinya dikelompokkan: installer, file kembar, tangkapan layar lama, dan lainnya."),
                tr("See files as pictures in a grid or as a list, and look at one large before you decide.",
                   "File bisa dilihat sebagai grid bergambar atau daftar, dan dibuka besar dulu sebelum kamu memutuskan."),
                tr("A short tour for new users. You find it in the settings.",
                   "Tur singkat untuk yang baru memakai Prune. Bisa dibuka lagi dari pengaturan."),
                tr("A glass look, if you want it. Prune asks once, and the switch is in the settings.",
                   "Tampilan kaca, kalau kamu mau. Prune bertanya sekali, dan sakelarnya ada di pengaturan."),
                tr("Lights, snow and a hat around Christmas and New Year. You can turn them off.",
                   "Lampu, salju, dan topi di sekitar Natal dan Tahun Baru. Bisa dimatikan."),
                tr("Safer: Prune reads git projects without starting programs that their settings name.",
                   "Lebih aman: Prune membaca proyek git tanpa menjalankan program yang disebut di pengaturan proyeknya."),
            ]),
            ReleaseNotes(version: "0.3.1", lines: [
                tr("Fixed: lists could not be scrolled while Prune was busy uninstalling or cleaning up.",
                   "Perbaikan: daftar tidak bisa di-scroll selama Prune sedang meng-uninstall atau membersihkan."),
                tr("When another program keeps an app from being uninstalled, Prune now says which one, and no longer waits so long.",
                   "Kalau uninstall tertahan program lain, Prune sekarang menyebut programnya, dan tidak lagi menunggu lama."),
                tr("An app that needs permission has a button that opens the right settings.",
                   "App yang butuh izin macOS punya tombol yang langsung membuka pengaturannya."),
            ]),
            ReleaseNotes(version: "0.3.0", lines: [
                tr("A dark look. Pick light, dark or the same as macOS in the settings.",
                   "Tampilan gelap. Pilih terang, gelap, atau ikut macOS di pengaturan."),
                tr("The disk map shows every disk, with how much of it is free.",
                   "Jelajah disk menampilkan semua disk, lengkap dengan sisa ruangnya."),
                tr("Quitting apps counts only the memory that really comes back, and shows memory, swap and disk before and after.",
                   "Saat menutup app, yang dihitung hanya memori yang benar-benar kembali. Memori, swap, dan disk sebelum dan sesudahnya juga ditampilkan."),
                tr("See what starts with your Mac, who made it and where it is.",
                   "Lihat apa saja yang ikut menyala bersama Mac, siapa pembuatnya, dan di mana letaknya."),
                tr("Uninstall: sort by size, name or install date, and choose which leftover files go along.",
                   "Uninstall: urutkan menurut ukuran, nama, atau tanggal pasang, dan pilih sisa file mana yang ikut dibuang."),
                tr("Home shows your Mac's model, processor, memory and disks.",
                   "Beranda menampilkan model, prosesor, memori, dan disk Mac kamu."),
                tr("Fixed: a scan no longer asks for access to Apple Music.", "Perbaikan: pemindaian tidak lagi meminta akses ke Apple Music."),
            ]),
            ReleaseNotes(version: "0.2.0", lines: [
                tr("A new look: the menu is at the top, and Home starts with one scan button.",
                   "Tampilan baru: menunya di atas, dan Beranda dimulai dari satu tombol pindai."),
                tr("Work: tick any task or folder, then choose the Trash or deleting it for good.",
                   "Pekerjaan: centang pekerjaan atau folder mana saja, lalu pilih Trash atau hapus permanen."),
                tr("Uninstall also handles apps from Homebrew, open apps and apps that need your Mac's password.",
                   "Uninstall juga bisa untuk app dari Homebrew, app yang masih terbuka, dan app yang butuh password Mac."),
                tr("Git shows the history of every branch.", "Git menampilkan riwayat semua branch."),
                tr("Send feedback from inside the app.", "Kirim masukan langsung dari app."),
                tr("The first version for Windows.", "Versi pertama untuk Windows."),
            ]),
            ReleaseNotes(version: "0.1.0", lines: [
                tr("The first version: Clean, Optimize, Uninstall, Disk map, Work and Git, in English and Indonesian.",
                   "Versi pertama: Bersihkan, Optimalkan, Uninstall, Jelajah disk, Pekerjaan, dan Git, dalam bahasa Inggris dan Indonesia."),
            ]),
        ]
    }
}
