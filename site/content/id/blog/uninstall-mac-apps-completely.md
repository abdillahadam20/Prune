---
title: Cara uninstall aplikasi di Mac sampai bersih, termasuk sisa filenya
description: Menyeret app ke Trash tidak menghapus pengaturan dan datanya. Ini letak sisa filenya dan cara menghapusnya dengan aman.
date: "2026-12-24"
---

Waktu kamu menyeret app ke Trash, yang hilang cuma app-nya. Pengaturan, data tersimpan, dan cache-nya tetap ada di folder Library. Ini enak kalau kamu mau memasangnya lagi. Kalau tidak, file itu bisa diam di sana bertahun-tahun, dan kadang ukurannya lebih besar dari app-nya.

## Cek dulu, ada uninstaller-nya atau tidak

Ada app yang punya cara hapus sendiri, entah menu Uninstall di dalam app atau file uninstaller di folder Aplikasi. Kalau ada, pakai itu. Apalagi untuk VPN, antivirus, dan driver audio, karena sebagian komponennya dipasang di luar folder Aplikasi.

Untuk app lain, tutup dulu app-nya, lalu seret ke Trash. Trash-nya jangan dikosongkan dulu.

## Letak sisa filenya

Di Finder, pilih **Buka > Buka Folder**, ketik `~/Library`, lalu cari nama app atau pembuatnya di folder ini:

| Folder | Isinya |
| --- | --- |
| `Application Support` | Data tersimpan, biasanya paling besar |
| `Caches` | File sementara |
| `Preferences` | Pengaturan, dalam file berakhiran `.plist` |
| `Containers` dan `Group Containers` | Data app dari App Store |
| `Saved Application State` | Catatan jendela yang terakhir terbuka |
| `LaunchAgents` | File kecil yang menjalankan sesuatu waktu kamu login |
| `Logs` | Log |

Banyak yang namanya bukan nama app, tapi kode seperti `com.example.notes`. Selama app-nya masih terpasang, kodenya bisa dicek di Terminal:

```sh
osascript -e 'id of app "Notes"'
```

## Jangan sampai salah hapus

Patokannya nama yang persis sama. Folder `Google` dipakai semua app Google di Mac kamu. Kalau kamu hapus gara-gara Chrome sudah tidak dipakai, Google Drive bisa ikut bermasalah. `Adobe` dan `Microsoft` juga begitu.

Pindahkan ke Trash dulu, jangan langsung dihapus, lalu pakai Mac seperti biasa beberapa hari. Kalau ada app lain yang jadi error, foldernya masih bisa dikembalikan.

## App dari Homebrew

App yang dipasang lewat Homebrew sebaiknya dihapus lewat Homebrew juga. Kalau tidak, Homebrew mengira app-nya masih ada.

```sh
brew uninstall --cask nama-app
```

Tambahkan `--zap` kalau pengaturan dan data yang dikenali Homebrew mau ikut dihapus. Yang ini tidak lewat Trash, jadi pastikan dulu sebelum menjalankannya.

## Pakai Prune

[Prune](/id) adalah app Mac gratis dan open source buatan kami. Layar [Uninstall](/id/guide/uninstall)-nya menunjukkan ukuran tiap app beserta filenya, dan yang tiga bulan tidak dipakai ditaruh paling depan. Tidak ada yang dicentang otomatis, dan yang dipindahkan Prune masuk ke Trash. Folder Containers tidak disentuh karena dijaga macOS, jadi cek sendiri kalau mau benar-benar bersih.
