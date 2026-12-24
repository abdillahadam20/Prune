---
title: Git
description: Commit, push, dan buka pull request dari layar Git, atau lanjutkan di app lain.
order: 4
section: Screens
---

Layar **Git** bekerja pada satu folder proyek dalam satu waktu. Klik nama proyeknya untuk pindah proyek, dan branch di sebelahnya untuk berpindah di antara pekerjaannya.

## Membuka pekerjaan di app lain

Untuk hal yang tidak dilakukan Prune, klik **Buka di** pada sebuah pekerjaan untuk melanjutkan di app yang kamu punya, misalnya SourceGit, GitKraken, Fork, Sourcetree, atau VS Code.

## Commit, push, dan membuka pull request

- **Branch** ada di menu di sebelah nama proyek. Pindahkan folder ke branch lain, atau buat branch baru dari posisimu sekarang. Perubahan yang belum di-commit ikut pindah, dan kalau perubahan itu menghalangi, git menolak dan tidak ada yang berubah.
- **Commit** mendaftar file yang berbeda dari commit terakhir. Klik satu file untuk melihat barisnya. Centang yang memang satu kelompok, tulis apa yang kamu ubah, lalu commit. File yang mungkin menyimpan password, seperti `.env`, mulai dalam keadaan tidak tercentang.
- **Push** mengirim commit-mu ke branch dengan nama yang sama, setelah menanyakan dulu. Prune tidak pernah force-push.
- **Pull** menarik commit baru kalau tidak perlu merge. Kalau kedua sisi punya commit baru, Prune memberi tahu dan menyerahkan merge-nya ke app git kamu.
- **Pull request** membuka formulir di GitHub atau GitLab di browser kamu, dengan branch yang sudah terisi.
- **Riwayat** menunjukkan commit dari satu branch atau semuanya: siapa yang membuatnya, pesan lengkapnya, dan apa yang berubah di tiap file.

Prune memakai login git dan hook yang sudah kamu punya. Tidak ada tombol untuk merge, rebase, atau membuang perubahan.
