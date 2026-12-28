---
title: Memasang
description: Dua cara memasang Prune, dan cara membukanya pertama kali.
order: 1
section: Start
---

Halaman ini untuk Mac. Kalau kamu memakai PC, baca [Prune di Windows](/id/guide/windows) atau [Prune di Linux](/id/guide/linux).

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

Sekali sehari Prune bertanya ke GitHub apakah ada versi baru. Kalau ada, Prune bertanya apakah kamu mau memasangnya, dan tombol hijau tetap ada di kanan atas, misalnya **Perbarui ke 0.6.0**. Klik kapan pun kamu mau: Prune mengunduh versi baru, memeriksa filenya, lalu terbuka lagi. Pengaturanmu tetap ada. Versi yang isinya hanya perbaikan, misalnya 0.5.1, terpasang sendiri saat Prune tidak kamu pakai. Kalau kamu mau memutuskan sendiri, matikan **Pasang Perbaikan Kecil Otomatis** di pengaturan.

Mau mengecek sekarang juga? Buka pengaturan, ikon gerigi di kanan atas. Cek harian juga bisa dimatikan di situ.

Kalau memakai Homebrew, kamu juga bisa menjalankan `brew upgrade --cask prune`.

## Saat pertama kali dibuka

Prune menanyakan di mana ia boleh mencari pekerjaanmu, dan belum memindai apa pun sebelum kamu menjawab. **Carikan otomatis** mencari di folder home kamu. **Saya pilih foldernya** hanya mencari pekerjaan di folder yang kamu pilih. Kamu bisa menggantinya nanti di bagian bawah layar Pekerjaan, setelah memilih folder.

Setelah pemindaian pertama, tur singkat menunjukkan bagian yang paling sering dipakai. Kamu bisa melewatinya, atau membukanya lagi dari pengaturan.

## Ubah tampilan

Buka pengaturan, ikon gerigi di kanan atas, lalu pilih terang, gelap, atau ikut sistem. **Efek kaca** membuat kartunya tembus pandang. Kalau tulisannya jadi susah dibaca, matikan lagi di tempat yang sama. **Hiasan musiman** adalah lampu dan salju di sekitar Natal dan Tahun Baru.
