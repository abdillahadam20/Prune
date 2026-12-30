---
title: Uninstall
description: App yang jarang dipakai, dihapus bersama file yang ditinggalkannya.
order: 8
section: Screens
---

Sebuah app dianggap jarang dipakai kalau tidak menunjukkan tanda dipakai selama tiga bulan. macOS tidak selalu mencatat kapan app dibuka, jadi Prune memakai tanggal terakhir datanya berubah.

![Layar Uninstall dengan app yang jarang dipakai.](/img/id/screen-uninstall.webp){width="1120" height="700" loading="lazy"}

Tidak ada yang tercentang otomatis. Centang app yang mau dihapus lalu jalankan rencananya, atau klik **Uninstall** di barisnya. Dua-duanya bertanya dulu.

Kalau ada yang berbeda, barisnya memberi tahu:

| Barisnya bilang | Artinya |
| --- | --- |
| masih terbuka | Prune menutup app-nya dulu dengan cara biasa, jadi simpan dulu pekerjaanmu di sana. Kalau tidak mau tertutup, uninstall-nya dilewati. Kalau app itu sedang dipakai program lain, Prune menyebut program mana yang perlu ditutup. |
| dari Homebrew | Homebrew yang meng-uninstall, dan app-nya dihapus permanen. Sisa filenya masuk Trash. |
| minta password | macOS menampilkan jendela password-nya sendiri. Prune tidak pernah melihat yang kamu ketik. |
| butuh izin macOS | Klik **Beri izin**, lalu nyalakan Prune di Manajemen App pada Privasi & Keamanan, setelah itu buka Prune lagi. |
| Salin perintah brew | Yang ini tidak bisa dilakukan Prune. Tempel perintahnya di terminal. |

Daftarnya bisa diurutkan menurut ukuran, nama, atau tanggal pasang.

Sebelum uninstall dijalankan, Prune menampilkan sisa file tiap app beserta ukurannya. Lepas centang untuk yang mau disimpan, misalnya kalau app itu nanti mau dipasang lagi.

Sebagian app juga menyimpan file di folder seperti `.config` dan `.local`. Prune menemukannya dari nama saja, dan bisa jadi pemiliknya alat lain yang namanya sama, jadi file itu ditampilkan tanpa centang. Selama masih ada program yang berjalan dari sana, file itu tidak dihapus. Hentikan programnya lalu pindai ulang kalau mau ikut dihapus.
