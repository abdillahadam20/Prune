---
title: Pekerjaan
description: Pekerjaan selesai, folder yang kamu kerjakan, dan apa yang Prune simpan.
order: 3
section: Screens
---

Pekerjaan di sini adalah worktree git: salinan kedua sebuah proyek, dibuat supaya seseorang, sering kali agen AI, bisa mengerjakan satu hal tanpa menyentuh yang lain.

Pekerjaan tanpa git juga muncul. **Folder yang kamu kerjakan** mendaftar folder di Desktop, Documents, dan Downloads yang file-nya berubah dalam 30 hari terakhir. Klik satu folder untuk melihat file apa saja yang berubah, atau membuka file terbarunya. Prune tidak bisa tahu kapan pekerjaan itu selesai, jadi Prune tidak pernah mencentang folder ini sendiri.

| Kelompok | Artinya |
| --- | --- |
| Sedang dikerjakan | Ada program yang memakainya, atau ada pekerjaan baru yang belum digabung. |
| Selesai, aman dihapus | Semuanya sudah ada di versi utama dan tidak ada yang cuma ada di sini. |
| Perlu dicek dulu | Sudah digabung tapi masih menyimpan file lokal, atau 30 hari tidak disentuh. |

## Pilih folder yang dicek

Klik **Pilih folder** lalu tentukan folder mana pun, termasuk di disk eksternal. Prune mencari tahu sendiri isinya. Proyek git dapat satu baris dengan branch dan file yang belum di-commit. Folder lain dapat satu baris dengan perubahan terakhir, file terbaru, dan ukurannya.

Folder pilihanmu lalu menggantikan tiga tempat yang biasa. Proyek git tetap dicari di seluruh folder home kamu, kecuali kamu klik **Cek folder saya saja** di bagian bawah. Untuk kembali, klik **Keluarkan dari daftar** di samping masing-masing folder. Foldernya sendiri tetap di tempatnya.

Sudah selesai dengan sebuah folder? Buka foldernya lalu klik **Tandai selesai**. Folder itu pindah ke kelompoknya sendiri, dan kembali kalau ada file di dalamnya yang berubah.

## Melihat isi pekerjaan

Klik sebuah pekerjaan untuk melihat branch, folder, ukuran, program yang berjalan, file yang belum di-commit, dan commit-nya. Dari situ kamu bisa membuka foldernya di Finder atau di terminal.

![Pekerjaan yang sudah digabung tapi tetap disimpan, karena file .env-nya cuma ada di situ.](/img/id/kept.webp){width="1120" height="700" loading="lazy"}

## Menghapus pekerjaan yang belum selesai

Pekerjaan atau folder bisa kamu centang sendiri, walaupun belum selesai. Prune tidak pernah mencentangnya untukmu. Setelah klik **Bersihkan sekarang…**, kamu pilih: ke Trash atau hapus permanen. Branch pekerjaannya tetap disimpan. Pekerjaan yang sedang dipakai program atau dikunci git tidak bisa dicentang.

## Kalau pekerjaan selesai tidak bisa dihapus

Halamannya menyebut alasannya. Paling sering ada file lokal, seperti `.env`, yang berbeda dari yang ada di folder utamamu. Salin yang kamu butuhkan, hapus file itu dari pekerjaannya, lalu klik **Pindai ulang**.
