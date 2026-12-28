---
title: Prune di Linux
description: Cara memasang Prune di Ubuntu, Debian, Linux Mint, dan lainnya, dan apa bedanya dengan versi Mac.
order: 1.6
section: Start
---

Kamu butuh PC 64-bit dengan prosesor Intel atau AMD. File `.deb` untuk Ubuntu 22.04, Debian 12, Linux Mint 21, atau versi setelahnya. Untuk Linux lain, pakai AppImage.

## Memasang .deb

1. [Unduh Prune.deb](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.deb).
2. Buka terminal di folder tempat file itu diunduh, lalu jalankan:

   ```sh
   sudo apt install ./Prune.deb
   ```

3. Buka Prune dari menu aplikasi.

Untuk menghapusnya lagi, jalankan `sudo apt remove prune`.

## Atau pakai AppImage

AppImage itu satu file yang bisa langsung dibuka tanpa dipasang.

1. [Unduh Prune.AppImage](https://github.com/abdillahadam20/Prune/releases/latest/download/Prune.AppImage).
2. Klik kanan file-nya, buka **Properties**, lalu izinkan file itu dijalankan sebagai program. Lewat terminal: `chmod +x Prune.AppImage`.
3. Klik dua kali.

Kalau di Ubuntu tidak terjadi apa-apa, berarti FUSE belum ada. Pasang dengan `sudo apt install libfuse2`, atau `libfuse2t64` di Ubuntu 24.04 ke atas.

Layar Pekerjaan dan Git memakai git. Kalau git belum terpasang, layar lainnya tetap jalan seperti biasa.

## Bedanya dengan versi Mac

| Di Linux | Yang terjadi |
| --- | --- |
| Optimalkan | Prune menampilkan memori yang dipakai tiap app yang terbuka. Menutupnya kamu lakukan sendiri. |
| Aplikasi, pengganti Uninstall | Prune menampilkan daftar app dan ruang yang dipakainya. Menghapusnya lewat toko aplikasi. |
| Jelajah disk | Folder home kamu, lalu `/usr`, `/var`, dan `/opt`. Folder yang hanya boleh dibaca administrator tidak ikut dihitung. |
| Pekerjaan yang belum selesai dan folder tanpa git | Kamu pilih: ke Trash atau hapus permanen. |

Ini versi Linux pertama, dan belum banyak yang mencobanya. Kalau ada yang aneh, [kabari kami](/id/feedback) dan sebutkan Linux yang kamu pakai.

## Memperbarui Prune

Sekali sehari Prune bertanya ke GitHub apakah ada versi baru. Kalau ada, halaman unduhannya dibuka, dan kamu memasang file barunya dengan cara yang sama. Cek harian bisa dimatikan di pengaturan, ikon gerigi di kanan atas.
