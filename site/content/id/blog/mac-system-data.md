---
title: Kenapa Data Sistem di Mac besar banget, dan apa yang boleh dihapus?
description: Apa saja yang dihitung macOS sebagai Data Sistem, cara mencari folder penyebabnya, dan mana yang aman dihapus.
date: "2026-12-24"
image: /og/mac-system-data.png
tags: [disk]
lead: true
---

::short-answer
Data Sistem adalah semua yang tidak bisa dikelompokkan macOS sebagai app, foto, atau dokumen. Cache aman dihapus. Data tersimpan milik app jangan.
::

## Cari folder yang besar

Kebanyakan disembunyikan Finder. Tempel ini di Terminal. Perintahnya cuma mengukur.

```sh
cd ~
du -sh Library/{Caches,Developer,Containers,pnpm} .npm .gradle 2>/dev/null
```

Wajar kalau ada yang tidak muncul. Mac yang tidak pernah dipakai membuat app Android, misalnya, biasanya tidak punya `.gradle`.

## Mana yang boleh dihapus

Tutup dulu app-nya. Semua folder ini ada di folder home kamu.

::file-rows
---
rows:
  - { name: "Library/Caches", note: "File sementara milik app", verdict: "Nanti dibuat lagi", tone: go }
  - { name: ".npm/_cacache", note: "Paket yang diunduh npm", verdict: "Install berikutnya lebih lama", tone: go }
  - { name: ".gradle/caches", note: "Unduhan dan hasil build Gradle", verdict: "Build berikutnya lebih lama", tone: go }
  - { name: "Library/Developer/Xcode/DerivedData", note: "Hasil build Xcode", verdict: "Nanti dibuat lagi", tone: go }
  - { name: "Library/Containers", note: "Data app, termasuk disk Docker", verdict: "Hapus dari dalam app-nya", tone: stay }
  - { name: "Library/Application Support", note: "Data tersimpan dan pengaturan", verdict: "Kecuali app-nya sudah dihapus", tone: stay }
---
::

Folder `/System` dan `/Library` biarkan saja.

## Masih penuh?

- **Cadangan iPhone lama** bisa puluhan gigabyte. Sambungkan iPhone, pilih di Finder, lalu klik **Kelola Cadangan**. Sisakan yang terbaru.
- **Snapshot Time Machine** sehari terakhir ada di disk kamu. macOS menghapusnya sendiri kalau butuh ruang.
- **Trash** tetap dihitung sampai kamu kosongkan. Setelah itu restart, supaya swap ikut bersih.

::try-prune{title="Atau biar Prune yang mencari"}
[Jelajah disk](/id/guide/disk-map) menunjukkan ukuran folder tersembunyi, dan [Bersihkan](/id/guide/clean) menghapus cache app, npm, pnpm, dan Gradle setelah kamu konfirmasi. Gratis dan open source.
::
