---
title: Pekerjaan
description: Tugas selesai, folder yang kamu kerjakan, dan apa yang Prune simpan.
order: 3
section: Screens
---

Tugas di sini adalah worktree git: salinan kedua sebuah proyek, dibuat supaya seseorang, sering kali agen AI, bisa mengerjakan satu hal tanpa menyentuh yang lain.

Pekerjaan tanpa git juga muncul. **Folder yang kamu kerjakan** mendaftar folder di Desktop, Documents, dan Downloads yang file-nya berubah dalam 30 hari terakhir. Klik satu folder untuk melihat file apa saja yang berubah, atau membuka file terbarunya. Prune tidak bisa tahu kapan pekerjaan itu selesai, jadi dia tidak pernah menawarkan menghapus folder ini.

| Kelompok | Artinya |
| --- | --- |
| Sedang dikerjakan | Ada program yang memakainya, atau ada pekerjaan baru yang belum di-merge. |
| Selesai, aman dihapus | Semuanya sudah ada di versi utama dan tidak ada yang cuma ada di sini. |
| Perlu dicek dulu | Sudah di-merge tapi masih menyimpan file lokal, atau 30 hari tidak disentuh. |

## Pilih folder yang dicek

Klik **Pilih folder** lalu tentukan folder mana pun, termasuk di disk eksternal. Prune mencari tahu sendiri isinya. Proyek git dapat satu baris dengan branch dan file yang belum di-commit. Folder lain dapat satu baris dengan perubahan terakhir, file terbaru, dan ukurannya.

Folder pilihanmu lalu menggantikan tiga tempat yang biasa. Proyek git tetap dicari di seluruh folder home kamu, kecuali kamu klik **Cek folder saya saja** di bagian bawah. Untuk kembali, klik **Keluarkan dari daftar** di samping masing-masing folder. Foldernya sendiri tetap di tempatnya.

Sudah selesai dengan sebuah folder? Buka foldernya lalu klik **Tandai selesai**. Folder itu pindah ke kelompoknya sendiri, dan kembali kalau ada file di dalamnya yang berubah.

## Melihat isi tugas

Klik sebuah tugas untuk melihat branch, folder, ukuran, program yang berjalan, file yang belum di-commit, dan commit-nya. Dari situ kamu bisa membuka foldernya di Finder atau di terminal.

![Tugas yang sudah di-merge tapi tetap disimpan, karena file .env-nya cuma ada di situ.](/img/kept.png){width="782" height="640" loading="lazy"}

## Kalau tugas selesai tidak mau pergi

Halamannya menyebut alasannya. Paling sering ada file lokal, seperti `.env`, yang berbeda dari yang ada di folder utamamu. Salin yang kamu butuhkan, hapus file itu dari tugasnya, lalu klik **Pindai ulang**.
