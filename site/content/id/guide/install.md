---
title: Memasang
description: Dua cara memasang Prune, dan cara membukanya pertama kali.
order: 1
section: Start
---

Kamu butuh macOS 14 atau lebih baru. Prune jalan di Mac dengan Apple silicon maupun Intel.

## Lewat dmg

1. [Unduh Prune.dmg](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.dmg) lalu buka.
2. Seret Prune ke folder Applications.

## Lewat Homebrew

```sh
brew install --cask abdillahadam20/tap/prune
```

## Membukanya pertama kali

macOS bilang tidak bisa memeriksa Prune, karena Prune belum ditandatangani dengan akun developer Apple berbayar. Ini terjadi di kedua cara memasang, sekali untuk tiap versi.

1. Buka Prune lalu tutup peringatannya.
2. Buka Pengaturan Sistem, masuk ke Privasi & Keamanan, gulir ke bawah, dan klik **Tetap Buka** di samping Prune.

## Memperbarui Prune

Sekali sehari Prune bertanya ke GitHub apakah ada versi baru. Kalau ada, tombol hijau **Perbarui** muncul di kiri bawah. Klik kapan pun kamu mau: Prune mengunduh versi baru, memeriksa filenya, lalu terbuka lagi. Pengaturanmu tetap ada, dan tidak ada yang dipasang tanpa klik itu.

Mau mengecek sekarang juga? Klik **Cek pembaruan** di tempat yang sama. Untuk mematikan cek harian, buka menu Prune di atas layar dan hapus centang **Cek Pembaruan Tiap Hari**.

Kalau memakai Homebrew, kamu juga bisa menjalankan `brew upgrade --cask prune`.

## Saat pertama kali dibuka

Prune menanyakan di mana ia boleh mencari pekerjaanmu, dan belum memindai apa pun sebelum kamu menjawab. **Carikan otomatis** mencari di folder home kamu. **Saya pilih foldernya** hanya mencari pekerjaan di folder yang kamu pilih. Kamu bisa menggantinya nanti di bagian bawah layar Pekerjaan, setelah memilih folder.
