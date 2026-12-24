---
title: Cara membersihkan git worktree lama tanpa kehilangan kerjaan
description: Worktree mana yang aman dihapus, kenapa git menghapus file .env tanpa peringatan, dan apa yang dilakukan setelah squash merge.
date: "2026-12-24"
---

Git worktree adalah folder kedua dari proyek yang sama, di branch lain. Jumlahnya cepat menumpuk, apalagi kalau kamu menyuruh beberapa AI agent mengerjakan tugas berbeda sekaligus. Tiap worktree yang pernah di-install punya `node_modules` sendiri, jadi sepuluh worktree yang terlupakan bisa makan bergiga-giga.

`git worktree remove` menjaga sebagian file kamu, tapi tidak semuanya. Semua kasus di bawah ini sudah kami coba dengan git 2.56.

## Lihat dulu yang ada

```sh
git worktree list
git fetch
git branch --merged origin/main
```

Baris pertama menampilkan folder dan branch-nya. Baris terakhir menampilkan branch yang isinya sudah masuk semua ke versi utama. Ganti jadi `origin/master` kalau proyekmu memakai itu. Worktree di branch tersebut adalah calon yang bisa dihapus.

Branch yang baru dibuat dan belum ada commit-nya juga ikut muncul di daftar itu. Pastikan bukan yang baru kamu mulai tadi pagi.

## Yang diperingatkan git

Kalau di worktree ada file yang berubah atau file baru yang belum dikenal git, git menolak:

```
fatal: '../shop-fix' contains modified or untracked files, use --force to delete it
```

Jangan langsung menambahkan `--force`. Buka foldernya dan jalankan `git status` dulu.

## Yang dihapus git diam-diam

File yang ada di `.gitignore` tidak dihitung sebagai file baru. Kami membuat worktree berisi file `.env` yang di-ignore seperti biasa, lalu menjalankan `git worktree remove`. Foldernya langsung hilang bersama `.env`, tanpa pesan apa pun.

Jadi sebelum menghapus, lihat dulu file yang di-ignore:

```sh
git -C ../shop-fix status --ignored --short
```

Baris dengan `!!` adalah file yang di-ignore. `node_modules/` dan `dist/` boleh hilang. Kalau ada `.env`, database lokal, atau catatan, bandingkan dengan yang di folder utama dan salin yang belum ada.

## Hapus

```sh
git worktree remove ../shop-fix
git branch -d fix/total
```

`-d` huruf kecil cuma menghapus branch yang sudah digabung, jadi sekalian jadi pengecekan kedua.

## Setelah squash merge

Kalau timmu memakai squash di pull request, git tidak tahu bahwa branch-nya sudah digabung, karena commit di main adalah commit baru. Branch-nya tidak muncul di `git branch --merged`, dan `git branch -d` menolak:

```
error: the branch 'fix/squash' is not fully merged
```

Cek pull request-nya di GitHub. Kalau sudah digabung dan setelah itu kamu tidak commit apa-apa lagi, branch-nya boleh dihapus dengan `git branch -D`. Kalau ragu, simpan saja branch-nya. Ukurannya hampir tidak ada, yang besar itu foldernya.

## Foldernya sudah telanjur dihapus

Git masih menyimpan catatannya. Bersihkan dengan:

```sh
git worktree prune
```

Perintah ini tidak menghapus file apa pun. Tambahkan `-n -v` kalau mau lihat dulu apa yang akan dibersihkan.

## Pakai Prune

Kami membuat [Prune](/id), app Mac gratis dan open source, karena capek mengecek semua ini satu per satu. Layar [Pekerjaan](/id/guide/work) memeriksa worktree dari semua proyekmu sekaligus. Yang langsung tercentang cuma yang sudah digabung, tidak ada perubahan yang belum di-commit, dan tidak punya file lokal yang berbeda dari folder utama. Sisanya disertai alasan kenapa belum boleh dihapus. Prune tidak pernah memakai `--force`.
