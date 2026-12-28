---
title: Apa itu Prune? Pembersih Mac, Windows, dan Linux gratis yang selalu tanya dulu
description: Apa saja yang ditemukan Prune, apa yang tidak pernah disentuh, bedanya dengan bersih-bersih manual, dan kapan kamu tidak butuh.
date: "2026-12-27"
image: /og/what-is-prune.png
tags: [prune, disk]
---

::short-answer
Prune adalah app gratis dan open source yang menunjukkan apa yang memenuhi Mac, PC Windows, atau PC Linux kamu, lalu hanya menghapus yang kamu konfirmasi. Yang dicari: cache, app yang tidak pernah dibuka, app yang menganggur di memori, dan worktree git lama.
::

## Apa saja yang dibersihkan Prune?

| Layar | Yang kamu temukan di sana |
| --- | --- |
| Bersihkan | File sementara milik app, npm, pnpm, dan Gradle, cache build Docker, dan salinan pekerjaan git yang sudah selesai |
| Uninstall | App yang sudah berbulan-bulan tidak dibuka, beserta file sisanya |
| Optimalkan | App yang terbuka dan memakai memori, padahal sudah lama tidak dipakai |
| Jelajah disk | Folder besar yang tidak ditampilkan Finder atau File Explorer |
| Pekerjaan | Proyek dan folder yang baru kamu kerjakan, termasuk Downloads |

Semua yang kamu centang di layar mana pun masuk ke satu rencana di bawah jendela. Tulisan di tombolnya, misalnya **Bersihkan 2,9 GB…**, menyebutkan apa yang akan terjadi. Setelah itu masih ada satu langkah lagi yang menampilkan semua isinya sebelum ada yang dihapus.

![Layar Bersihkan dengan pekerjaan selesai dan file sementara yang tercentang.](/img/id/screen-clean.webp){width="1120" height="700" loading="lazy"}

## Apa yang tidak disentuh?

Memindai cuma membaca. Waktu kamu membersihkan pun, Prune punya batas:

- Cache milik app yang sedang terbuka dilewati, begitu juga milik macOS sendiri.
- Pengaturan, password, dan data tersimpan tidak ditawarkan untuk dibersihkan.
- Pekerjaan yang tidak ada salinannya, seperti perubahan yang belum di-commit atau file `.env` lokal, tidak pernah dicentang otomatis.
- Volume, container, dan image Docker yang punya nama tetap ada, kecuali kamu mencentangnya sendiri.

Ada yang tidak bisa dikembalikan. Cache dihapus permanen, karena app pemiliknya akan membuatnya lagi. App yang di-uninstall di Mac masuk Trash, kecuali yang dipasang lewat Homebrew. Daftar lengkapnya ada di panduan [apa yang bisa dibatalkan](/id/guide/undo).

## Perlu app untuk ini?

Tidak selalu. Kalau disk kamu penuh cuma setahun sekali, [bersihkan Data Sistem secara manual](/id/blog/mac-system-data) lewat Terminal dan Finder. Kalau cuma satu app yang mau dibuang, [uninstall sendiri](/id/blog/uninstall-mac-apps-completely) juga cukup beberapa menit.

Prune berguna kalau disk kamu penuh terus. Developer pasti kenal polanya: tiap proyek membawa paketnya sendiri, dan agen AI meninggalkan satu salinan proyek untuk setiap tugas. Mengecek satu per satu [worktree mana yang aman dihapus](/id/blog/clean-up-git-worktrees) lama-lama capek juga.

Prune tidak membuat Mac yang sehat jadi lebih cepat. Kalau disk masih lega dan tekanan memorinya hijau, tidak ada yang perlu diperbaiki.

## Prune gratis? Aman?

Gratis, tanpa iklan, dan tidak perlu akun. [Kode sumbernya ada di GitHub](https://github.com/abdillahadam20/Prune), jadi siapa pun bisa memeriksa apa yang dihapusnya.

Hasil pindaian tetap di komputer kamu. Sekali sehari Prune bertanya ke GitHub apakah ada versi baru, dan ini bisa dimatikan. [Halaman privasi](/id/privacy) mencantumkan semua hal lain yang membuat Prune online, dan kapan.

Prune masih muda, dan versi Windows dan Linux-nya belum banyak yang mencoba. Baca dulu konfirmasinya sebelum kamu setujui.

## Kenapa komputer saya memberi peringatan?

macOS dan Windows memberi peringatan untuk app yang tidak punya tanda tangan developer berbayar, dan Prune belum punya. Kamu cukup mengizinkannya sekali untuk tiap versi. Caranya ada di panduan untuk [Mac](/id/guide/install) dan [Windows](/id/guide/windows).

## Apa syaratnya?

- **Mac:** macOS 14 ke atas, Apple silicon atau Intel.
- **Windows:** Windows 10 atau 11, 64-bit.
- **Linux:** Ubuntu 22.04, Debian 12, Linux Mint 21 ke atas, atau Linux 64-bit lain lewat AppImage. Yang belum bisa ada di [panduan Linux](/id/guide/linux).

::try-prune{title="Lihat apa yang memenuhi komputermu"}
Pasang Prune, biarkan memindai, lalu lihat-lihat. Tidak ada yang berubah sebelum kamu konfirmasi. [Bersih-bersih pertama](/id/guide) cuma lima langkah.
::
