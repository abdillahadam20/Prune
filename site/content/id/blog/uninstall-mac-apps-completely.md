---
title: Cara uninstall aplikasi di Mac sampai bersih, termasuk sisa filenya
description: Menyeret app ke Trash tidak menghapus pengaturan dan datanya. Ini letak sisa filenya dan cara menghapusnya dengan aman.
date: "2026-12-24"
image: /og/uninstall-mac-apps-completely.png
tags: [apps, disk]
---

::short-answer
Seret app ke Trash, lalu cari namanya di folder Library. Yang ketemu pindahkan ke Trash juga, dan tunggu beberapa hari sebelum dikosongkan.
::

## 1. Hapus app-nya

Cek dulu apakah ada uninstaller, di menu app atau di folder Aplikasi. VPN, antivirus, dan driver audio sering punya, karena sebagian isinya dipasang di tempat lain.

Tidak ada? Tutup app-nya, lalu seret ke Trash.

## 2. Cari sisa filenya

Di Finder, pilih **Buka > Buka Folder** dan ketik `~/Library`. Cari nama app atau pembuatnya di folder ini.

::file-rows
---
rows:
  - { name: "Application Support", note: "Data tersimpan, biasanya paling besar" }
  - { name: "Caches", note: "File sementara" }
  - { name: "Preferences", note: "Pengaturan, dalam file berakhiran .plist" }
  - { name: "Containers, Group Containers", note: "Data app dari App Store" }
  - { name: "LaunchAgents", note: "Menjalankan sesuatu waktu kamu login" }
---
::

Ada yang memakai kode seperti `com.example.notes`, bukan nama app. Selama app-nya masih terpasang, kodenya bisa dicek di Terminal:

```sh
osascript -e 'id of app "Notes"'
```

## 3. Jangan kebablasan

::file-rows
---
rows:
  - { name: "com.example.notes", note: "Persis app yang kamu hapus", verdict: "Boleh dihapus", tone: go }
  - { name: "Google, Adobe, Microsoft", note: "Dipakai semua app dari pembuat itu", verdict: "Simpan kalau app lainnya masih dipakai", tone: stay }
---
::

Kalau ada app lain yang jadi error, kembalikan foldernya dari Trash.

## Dipasang lewat Homebrew?

Hapus lewat Homebrew juga. Kalau tidak, Homebrew mengira app-nya masih ada. Dengan `--zap`, pengaturannya ikut dihapus permanen, tidak lewat Trash.

```sh
brew uninstall --cask nama-app
```

::try-prune{title="Prune mencarikan sisa filenya"}
[Uninstall](/id/guide/uninstall) menampilkan tiap app beserta filenya, dan yang tiga bulan tidak dibuka ditaruh paling depan. Yang dipindahkan Prune masuk ke Trash. Folder Containers dijaga macOS, jadi cek sendiri.
::
