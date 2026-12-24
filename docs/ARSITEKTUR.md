# Arsitektur Prune

Dokumen ini untuk siapa pun yang baru mengenal SwiftUI dan mau ikut membangun Prune. Bacalah sekali dari atas, lalu pakai bagian "Resep menambah fitur" setiap kali mengerjakan fitur baru.

## Tiga lapisan

Prune dibagi jadi tiga bagian. Aturan utamanya: logika tidak boleh tinggal di tampilan.

| Lapisan | Folder | Isinya | Boleh `import SwiftUI`? |
|---|---|---|---|
| Inti | `Sources/PruneCore` | Membaca git, memori, disk, app. Menjalankan aksi hapus. | Tidak |
| Alat terminal | `Sources/prune` | Perintah `prune ...` untuk mengecek hasil Inti tanpa UI. | Tidak |
| App | `Sources/PruneApp` | Jendela, layar, tombol. Hanya menampilkan dan memanggil Inti. | Ya |

Kenapa dipisah:
- **Inti bisa dites tanpa membuka app.** Tes di `Tests/PruneCoreTests` jalan dalam hitungan detik.
- **Hasil pemindaian bisa dicek dengan mata.** `swift run prune worktrees` harus sama dengan `git worktree list`. Kalau beda, salahnya di Inti, bukan di tampilan.
- **Aman.** Semua yang menghapus sesuatu ada di `PruneCore/Actions`, satu tempat yang mudah diperiksa.

## Struktur folder

```
Prune/
├── Package.swift              daftar target: PruneCore, prune, PruneApp, tes
├── Sources/
│   ├── PruneCore/
│   │   ├── Models/            data polos: Worktree, WorkItem, DiskUsage, AppInfo, PlanItem
│   │   ├── Scanners/          membaca sistem, tidak mengubah apa pun
│   │   ├── Actions/           satu-satunya tempat yang menghapus atau menutup sesuatu
│   │   └── Support/           Shell (menjalankan git), format angka
│   ├── prune/
│   │   └── main.swift         perintah terminal
│   └── PruneApp/
│       ├── App/               titik masuk, AppState, RootView (menu di atas + bar Rencana di bawah)
│       ├── DesignSystem/      warna, huruf, komponen yang dipakai berulang
│       └── Features/          satu folder per layar
│           ├── Overview/      Beranda
│           ├── Work/          Pekerjaan dan detailnya
│           ├── Clean/         Bersihkan
│           ├── Optimize/      Optimalkan
│           ├── Uninstall/
│           ├── DiskMap/       Jelajah disk
│           ├── Git/           perubahan, commit, push, riwayat
│           ├── Plan/          panel Rencana di kanan
│           └── Onboarding/    layar sambutan
├── Tests/PruneCoreTests/      tes untuk Inti
├── scripts/                   test.sh, bundle.sh, release.sh
├── design/                    desain FigCraft, logo, ikon
└── docs/                      dokumen ini
```

Aturan penamaan: kode dan nama file dalam bahasa Inggris, teks yang dilihat pengguna ditulis dalam dua bahasa sekaligus lewat `tr("English", "Indonesia")` di `PruneCore/Support/Language.swift`, jadi tidak ada teks yang bisa lupa diterjemahkan.

## Lima konsep SwiftUI yang dipakai di sini

Kamu tidak perlu menguasai seluruh SwiftUI. Prune hanya memakai lima hal ini.

1. **View adalah struct dengan `body`.** `body` menjelaskan tampilan berdasarkan data saat ini. Kamu tidak menyuruh layar berubah; kamu mengubah data, lalu SwiftUI menggambar ulang sendiri. Contoh: `ScreenHeader.swift`.
2. **`@Observable` untuk data bersama.** `AppState` menyimpan data yang dipakai banyak layar: hasil pindaian, item yang dicentang, layar yang sedang dibuka. Begitu salah satu nilainya berubah, semua layar yang memakainya ikut diperbarui.
3. **`@Environment` untuk mengambil data bersama.** Layar mengambil `AppState` dengan `@Environment(AppState.self)`, tidak perlu dioper dari layar ke layar. Contoh: `RootView.swift`.
4. **`@State` untuk data milik satu layar saja.** Misalnya filter yang sedang dipilih di Jelajah disk. Jangan dimasukkan ke `AppState` kalau tidak dipakai layar lain.
5. **`async` dan `Task` untuk pekerjaan lama.** Memindai disk bisa makan menit. Pekerjaan itu jalan di latar dengan `async`, dan hasilnya dimasukkan ke `AppState` supaya tampilan tidak macet.

## Alur data

```
Scanner (PruneCore)  ──hasil──▶  AppState  ──dibaca──▶  View
                                    ▲                    │
                                    └──── centang ───────┘
Tombol "Jalankan rencana" ──▶ Actions (PruneCore) ──▶ pindai ulang
```

- **Scanner** hanya membaca dan mengembalikan data. Tidak pernah menghapus.
- **AppState** memegang hasil pindaian dan daftar Rencana. Satu pengatur waktu memperbarui memori tiap 2 detik dan worktree tiap 10 detik.
- **View** tidak memanggil git atau sistem secara langsung. View hanya membaca `AppState` dan mengubah centang.
- **Actions** hanya dipanggil dari tombol "Jalankan rencana", setelah konfirmasi.

## Resep menambah fitur

Kerjakan satu fitur dari bawah ke atas, dan jangan lanjut ke langkah berikutnya sebelum langkah sebelumnya terbukti benar.

1. **Model.** Tulis struct datanya di `PruneCore/Models`. Contoh: `Worktree.swift`.
2. **Scanner dan tesnya.** Pisahkan bagian yang menjalankan perintah dari bagian yang mengolah hasilnya, supaya pengolahannya bisa dites dengan teks contoh. Contoh: `WorktreeScanner.parse` dan `WorktreeScannerTests.swift`.
3. **Perintah terminal.** Tambahkan perintah di `Sources/prune/main.swift`, lalu bandingkan hasilnya dengan perintah asli macOS atau git.
4. **AppState.** Tambahkan properti untuk hasilnya dan fungsi `async` untuk memuatnya.
5. **View.** Buat tampilan di `Features/NamaFitur/`, ikuti frame-nya di desain FigCraft.
6. **Action**, kalau fiturnya menghapus sesuatu. Uji dulu di repo atau folder percobaan, jangan di data asli.

## Urutan fitur

| Urutan | Fitur | Kenapa di urutan ini |
|---|---|---|
| 1 | Pemindai worktree dan status digabung | Ini alasan utama Prune dibuat |
| 2 | Memori, swap, disk | Mudah dan langsung terlihat hasilnya |
| 3 | Kerangka tampilan: menu, Beranda, Pekerjaan | Data dari langkah 1 dan 2 mulai terlihat |
| 4 | Ukuran folder dan file sementara, layar Bersihkan | Butuh pemindaian di latar |
| 5 | Rencana dan aksi hapus worktree dan cache | Bagian berisiko, dikerjakan setelah semua bacaan terbukti benar |
| 6 | Optimalkan: app menganggur | Daftar app saat login tidak bisa dibaca app lain, jadi Prune hanya membuka Pengaturan Sistem |
| 7 | Uninstall | Paling berisiko. App dari Homebrew cask dihapus lewat `brew uninstall`, supaya catatan Homebrew tetap benar. App yang butuh password dipindah oleh Finder, jadi macOS yang memintanya dan Prune tidak pernah melihatnya |
| 8 | Jelajah disk dan layar sambutan | Prune tidak memindai apa pun sebelum pengguna memilih tempat mencarinya |
| 9 | Bundle `.app`, `.dmg`, Homebrew | |

## Perintah sehari-hari

| Perintah | Gunanya |
|---|---|
| `swift build` | Mengompilasi semuanya |
| `./scripts/test.sh` | Menjalankan tes. Pakai ini, bukan `swift test`, selama Xcode belum terpasang |
| `swift run prune apps` | Menampilkan app yang terbuka dan memorinya, sama dengan kolom Memory di Activity Monitor |
| `swift run prune installed` | Menampilkan app terpasang, sisa filenya, dan tanda terakhir dipakai |
| `swift run prune storage` | Mengukur proyek, aplikasi, file sementara, dan tiap worktree |
| `swift run prune worktrees [folder]` | Memindai semua repo di folder (bawaan: home) dan mengelompokkan worktree-nya |
| `swift run prune folders [folder]` | Folder tanpa git di Desktop, Documents, dan Downloads yang berubah dalam 30 hari, atau semua proyek dan folder di dalam folder yang disebut. Hanya ditampilkan, tidak pernah dihapus |
| `swift run prune map` | Ukuran folder tersembunyi di home, beserta jenisnya |
| `swift run PruneApp` | Membuka app dari terminal |
| `./scripts/bundle.sh` | Membuat `dist/Prune.app` |
| `./scripts/release.sh` | Membuat `dist/Prune.dmg` untuk Apple silicon dan Intel, lalu mengisi versi dan sha256 di `Casks/prune.rb` pada repo `homebrew-tap` yang di-clone di sebelah repo ini |
| `swift scripts/icon.swift` | Menggambar ulang ikon app dari `design/logo/prune-icon.svg` |

## Rekomendasi untuk pemula SwiftUI

- **Pasang Xcode** (gratis dari App Store). Mac ini sekarang hanya punya Command Line Tools, yang cukup untuk build tetapi tidak punya Preview. Preview menampilkan layar langsung saat kode diketik, dan itu cara tercepat belajar SwiftUI. Buka folder ini di Xcode dengan File → Open, karena Xcode bisa membaca `Package.swift` langsung.
- **Satu layar, satu file kecil.** Kalau satu file View lewat dari sekitar 150 baris, pecah jadi komponen di folder fitur yang sama.
- **Komponen yang dipakai di dua layar atau lebih** pindah ke `DesignSystem/`.
- **Jangan tambah library luar** kecuali benar-benar perlu. Semua yang dibutuhkan Prune ada di Swift dan macOS.

## Font

Desain memakai Gilroy, tetapi Gilroy adalah font berbayar dan lisensinya tidak mengizinkan disertakan dalam app open source. Pilihannya:
- **SF Pro**, font bawaan macOS. Gratis, terasa paling native, dan sudah dipakai kerangka ini.
- **Plus Jakarta Sans**, font open source (lisensi OFL) buatan studio Indonesia, bentuknya mirip Gilroy.
