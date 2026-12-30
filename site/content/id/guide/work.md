---
title: Pekerjaan
description: Pekerjaan selesai, folder yang kamu kerjakan, dan apa yang Prune simpan.
order: 3
section: Screens
---

Pekerjaan di sini adalah worktree git: salinan kedua sebuah proyek, dibuat supaya seseorang, sering kali agen AI, bisa mengerjakan satu hal tanpa menyentuh yang lain.

Pekerjaan tanpa git juga muncul. **Folder yang baru berubah** mendaftar folder di Desktop, Documents, dan Downloads yang file-nya berubah dalam 30 hari terakhir. Klik satu folder untuk melihat isinya. Prune tidak bisa tahu kapan pekerjaan itu selesai, jadi Prune tidak pernah mencentang folder ini sendiri.

| Kelompok | Artinya |
| --- | --- |
| Sedang dikerjakan | Ada program yang memakainya, atau ada pekerjaan baru yang belum digabung. |
| Selesai, aman dihapus | Semuanya sudah ada di versi utama dan tidak ada yang cuma ada di sini. |
| Perlu dicek dulu | Sudah digabung tapi masih menyimpan file lokal, dibiarkan kosong lebih dari 3 hari, atau 30 hari tidak disentuh. |

Prune juga memberi tahu kalau semua file yang belum di-commit di sebuah pekerjaan sudah ada di versi utama. Pekerjaan itu tetap tidak dicentang otomatis.

Tiap pekerjaan menampilkan lokasi foldernya. Pekerjaan yang tidak punya branch sendiri, misalnya salinan untuk pengujian, menyebut branch mana yang punya commit yang sama. Kalau tidak ada, commit-nya bisa hilang saat foldernya dihapus, dan halamannya memberi tahu.

**Proyek di branch yang sudah digabung** mendaftar folder proyek yang masih berada di branch yang pekerjaannya sudah masuk versi utama. Klik satu untuk pindah branch di Git. Prune tidak menghapus atau memindahkan apa pun di situ.

Git di komputermu hanya tahu penggabungan yang sudah diunduh. Klik **Pull request** di bagian atas supaya Prune juga bertanya ke GitHub.

Panah melingkar di samping tiap daftar mengecek ulang pekerjaanmu. Hanya butuh beberapa detik, karena ukurannya tidak dihitung lagi.

## Per folder

Kalau proyekmu ada di lebih dari satu folder, misalnya `Sites` dan `Clients`, tiap folder dapat satu kartu berisi pekerjaan dan server yang jalan. Klik satu kartu untuk melihat folder itu saja, dan klik lagi untuk melihat semuanya.

## Server yang jalan

Dev server sering masih jalan setelah pekerjaannya selesai, misalnya yang dinyalakan Claude di sebuah pekerjaan. Prune mendaftar tiap server yang membuka port dan bekerja di dalam proyekmu, termasuk yang kamu nyalakan sendiri dengan `npm run dev`. Kamu bisa lihat jenisnya, port-nya, siapa yang menyalakan, dan memori yang dipakai.

- **Buka** menampilkan halamannya di browser.
- **Hentikan** ada di Mac. Prune bertanya dulu, lalu meminta server-nya berhenti, dan tidak pernah memaksa. Di Windows, tekan Ctrl+C di jendela tempat kamu menyalakannya, atau minta Claude menghentikannya.

Pekerjaan tidak bisa dihapus selama masih ada server yang jalan di dalamnya. Server di dalam Docker tidak ada di daftar ini.

## Pilih folder yang dicek

Klik **Pilih folder** lalu tentukan folder mana pun, termasuk di disk eksternal. Prune mencari tahu sendiri isinya. Proyek git dapat satu baris dengan branch dan file yang belum di-commit. Folder lain dapat satu baris dengan perubahan terakhir, file terbaru, dan ukurannya.

Folder pilihanmu lalu menggantikan tiga tempat yang biasa. Proyek git tetap dicari di seluruh folder home kamu, kecuali kamu klik **Cek folder saya saja** di bagian bawah. Untuk kembali, klik **Keluarkan dari daftar** di samping masing-masing folder. Foldernya sendiri tetap di tempatnya.

Sudah selesai dengan sebuah folder? Buka foldernya lalu klik **Tandai selesai**. Folder itu pindah ke kelompoknya sendiri, dan kembali kalau ada file di dalamnya yang berubah.

## Merapikan isi folder

Klik kartu **Folder** di bagian atas, lalu pilih Downloads, Documents, Desktop, atau folder yang kamu tambahkan sendiri. Prune mengelompokkan isinya, jadi kamu tidak perlu mengecek file satu per satu.

| Kelompok | Kenapa ada di situ |
| --- | --- |
| Installer | Biasanya tidak dibutuhkan lagi setelah app-nya terpasang. |
| File kembar | Isinya sama persis dengan file lain di folder itu. Satu tetap disimpan. |
| Arsip yang sudah dibuka | Folder dengan nama yang sama ada di sebelahnya. |
| Tangkapan layar lama | Umurnya lebih dari 30 hari. |
| Lama tidak dibuka | Lebih dari 6 bulan tidak dibuka atau diubah. Di Windows hanya perubahan yang dihitung. |
| Sisanya | Lihat sendiri dulu. Kelompok ini tidak punya tombol centang semua. |

Tidak ada yang dicentang otomatis. Centang satu kelompok, atau buka dulu dan pilih satu per satu, sebagai grid bergambar atau daftar. Setelah itu kamu pilih: ke Trash atau hapus permanen. Proyek git, folder bawaan sistem, dan file yang hanya ada di iCloud atau OneDrive tetap terlihat, tapi tidak bisa dicentang.

## Melihat isi pekerjaan

Klik sebuah pekerjaan untuk melihat branch, folder, ukuran, program yang berjalan, file yang belum di-commit, dan commit-nya. Dari situ kamu bisa membuka foldernya di Finder atau di terminal.

![Pekerjaan yang sudah digabung tapi tetap disimpan, karena file .env-nya cuma ada di situ.](/img/id/kept.webp){width="1120" height="700" loading="lazy"}

## Menghapus pekerjaan yang belum selesai

Pekerjaan atau folder bisa kamu centang sendiri, walaupun belum selesai. Prune tidak pernah mencentangnya untukmu. Setelah klik tombol hijau di kanan bawah, kamu pilih: ke Trash atau hapus permanen. Branch pekerjaannya tetap disimpan. Pekerjaan yang sedang dipakai program atau dikunci git tidak bisa dicentang.

## Kalau pekerjaan selesai tidak bisa dihapus

Halamannya menyebut alasannya. Paling sering ada file lokal, seperti `.env`, yang berbeda dari yang ada di folder utamamu. Di samping tiap file tertulis itu file apa: hasil build yang bisa dibuat lagi, pengaturan yang bisa berisi password, database, atau file yang tidak dikenal Prune. Kalau yang tersisa cuma hasil build, kamu bisa mencentang pekerjaannya sendiri. Selain itu, salin yang kamu butuhkan, hapus file itu dari pekerjaannya, lalu klik **Pindai ulang**.
